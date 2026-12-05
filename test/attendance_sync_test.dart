import 'dart:async';
import 'dart:io';

import 'package:cliccot_task/core/constants/hive_boxes.dart';
import 'package:cliccot_task/core/network/connectivity_monitor.dart';
import 'package:cliccot_task/data/adapters/attendance_hive_adapters.dart';
import 'package:cliccot_task/data/datasources/attendance_local_datasource.dart';
import 'package:cliccot_task/data/datasources/attendance_remote_datasource.dart';
import 'package:cliccot_task/data/repositories/attendance_repository_impl.dart';
import 'package:cliccot_task/data/sync/attendance_sync_service.dart';
import 'package:cliccot_task/domain/entities/attendance_record.dart';
import 'package:cliccot_task/domain/entities/attendance_status.dart';
import 'package:cliccot_task/domain/entities/student.dart';
import 'package:cliccot_task/domain/entities/sync_status.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

class FakeConnectivityMonitor implements ConnectivityMonitor {
  FakeConnectivityMonitor({bool initialOnline = false})
    : _isOnline = initialOnline;

  bool _isOnline;
  final StreamController<bool> _controller = StreamController<bool>.broadcast();

  void setOnline(bool value) {
    _isOnline = value;
    _controller.add(value);
  }

  @override
  bool? get simulatedOverride => !_isOnline;

  @override
  void setSimulatedOffline(bool? isOffline) {
    if (isOffline != null) {
      setOnline(!isOffline);
    }
  }

  @override
  Future<bool> get isOnline async => _isOnline;

  @override
  Stream<bool> get onConnectivityChanged => _controller.stream;

  @override
  void dispose() {
    _controller.close();
  }
}

class FlakyRemoteDataSource implements AttendanceRemoteDataSource {
  FlakyRemoteDataSource({this.failStudentIds = const {}});

  final Set<String> failStudentIds;
  final Set<String> processedIdempotencyKeys = <String>{};
  final List<AttendanceRecord> acceptedSubmissions = <AttendanceRecord>[];
  int totalCalls = 0;

  @override
  Future<RemoteSyncResult> submitAttendance(AttendanceRecord record) async {
    totalCalls++;
    if (failStudentIds.contains(record.studentId)) {
      throw const ApiException(
        statusCode: 500,
        message: 'Simulated 500 error',
        isRetryable: true,
      );
    }

    final alreadyProcessed = processedIdempotencyKeys.contains(
      record.idempotencyKey,
    );
    if (!alreadyProcessed) {
      processedIdempotencyKeys.add(record.idempotencyKey);
      acceptedSubmissions.add(record);
    }

    return RemoteSyncResult(
      compositeKey: record.compositeKey,
      idempotencyKey: record.idempotencyKey,
      deduplicated: alreadyProcessed,
      serverTimestamp: DateTime.now().toUtc(),
    );
  }
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('hive_attendance_test_');
    Hive.init(tempDir.path);
    registerAttendanceHiveAdapters();
  });

  tearDown(() async {
    await Hive.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'seeds 50 students and persists offline attendance in Hive across restart',
    () async {
      final local1 = await AttendanceLocalDataSource.open();
      final repo1 = AttendanceRepositoryImpl(localDataSource: local1);

      final students = await repo1.getStudents();
      expect(students.length, 50);

      await repo1.markAttendance(
        student: students[0],
        dateKey: '2026-12-04',
        status: AttendanceStatus.present,
      );
      await repo1.markAttendance(
        student: students[1],
        dateKey: '2026-12-04',
        status: AttendanceStatus.absent,
      );

      await Hive.close();

      Hive.init(tempDir.path);
      registerAttendanceHiveAdapters();
      final local2 = await AttendanceLocalDataSource.open();
      final repo2 = AttendanceRepositoryImpl(localDataSource: local2);

      final pending = await repo2.getPendingAndFailedRecords();
      expect(pending.length, 2);
      expect(pending[0].status, AttendanceStatus.present);
      expect(pending[0].syncStatus, SyncStatus.pending);
      expect(pending[1].status, AttendanceStatus.absent);
      expect(pending[1].syncStatus, SyncStatus.pending);
    },
  );

  test('auto-syncs pending records when connectivity returns and prevents duplicates', () async {
    final local = await AttendanceLocalDataSource.open();
    final repo = AttendanceRepositoryImpl(localDataSource: local);
    final connectivity = FakeConnectivityMonitor(initialOnline: false);
    final remote = SimulatedAttendanceRemoteDataSource(latency: Duration.zero);

    final syncService = AttendanceSyncService(
      repository: repo,
      remoteDataSource: remote,
      connectivityMonitor: connectivity,
    );
    await syncService.initialize();

    final students = await repo.getStudents();
    await repo.markAttendance(
      student: students[0],
      dateKey: '2026-12-04',
      status: AttendanceStatus.present,
    );
    await repo.markAttendance(
      student: students[0],
      dateKey: '2026-12-04',
      status: AttendanceStatus.absent,
    );

    expect((await repo.getPendingAndFailedRecords()).length, 1);

    connectivity.setOnline(true);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(await repo.getPendingAndFailedRecords(), isEmpty);
    expect(remote.serverEntries.length, 1);
    expect(remote.serverEntries.first.status, 'absent');
    expect(remote.totalRequestsReceived, 1);

    final syncedRecord = (await repo.getAllRecords()).first;
    final dupResult = await remote.submitAttendance(syncedRecord);
    expect(dupResult.deduplicated, isTrue);
    expect(remote.serverEntries.length, 1);

    syncService.dispose();
    connectivity.dispose();
  });

  test(
    'isolates partial API failures, schedules retry, and recovers on next pass',
    () async {
      final local = await AttendanceLocalDataSource.open();
      final repo = AttendanceRepositoryImpl(localDataSource: local);
      final connectivity = FakeConnectivityMonitor(initialOnline: true);

      final students = await repo.getStudents();
      await repo.markAttendance(
        student: students[0],
        dateKey: '2026-12-04',
        status: AttendanceStatus.present,
      );
      await repo.markAttendance(
        student: students[1],
        dateKey: '2026-12-04',
        status: AttendanceStatus.absent,
      );

      final flakyRemote = FlakyRemoteDataSource(
        failStudentIds: {students[1].id},
      );
      final syncService = AttendanceSyncService(
        repository: repo,
        remoteDataSource: flakyRemote,
        connectivityMonitor: connectivity,
        baseBackoff: const Duration(milliseconds: 50),
      );

      final report = await syncService.syncPendingRecords();
      expect(report.attempted, 2);
      expect(report.succeeded, 1);
      expect(report.failed, 1);

      final remaining = await repo.getPendingAndFailedRecords();
      expect(remaining.length, 1);
      expect(remaining.first.studentId, students[1].id);
      expect(remaining.first.syncStatus, SyncStatus.failed);
      expect(remaining.first.retryCount, 1);
      expect(remaining.first.nextRetryAt, isNotNull);

      flakyRemote.failStudentIds.clear();
      final retryReport = await syncService.syncPendingRecords(
        forceRetryFailed: true,
      );
      expect(retryReport.succeeded, 1);
      expect(retryReport.failed, 0);
      expect(await repo.getPendingAndFailedRecords(), isEmpty);

      syncService.dispose();
      connectivity.dispose();
    },
  );

  test('recovers stale syncing records back to pending on startup', () async {
    final studentBox = await Hive.openBox<Student>(HiveBoxes.students);
    final attendanceBox = await Hive.openBox<AttendanceRecord>(
      HiveBoxes.attendanceRecords,
    );
    final local = AttendanceLocalDataSource(
      studentBox: studentBox,
      attendanceBox: attendanceBox,
    );
    await local.seedDefaultStudentsIfEmpty();

    final staleRecord = AttendanceRecord(
      compositeKey: '2026-12-04_STU01',
      studentId: 'STU01',
      studentName: 'Aarav Sharma',
      rollNumber: 1,
      dateKey: '2026-12-04',
      status: AttendanceStatus.present,
      syncStatus: SyncStatus.syncing,
      idempotencyKey: 'idemp-1',
      revision: 1,
      updatedAt: DateTime.now(),
    );
    await local.saveRecord(staleRecord);

    final recoveredCount = await local.recoverStaleSyncingRecords();
    expect(recoveredCount, 1);

    final loaded = local.getRecordByKey('2026-12-04_STU01');
    expect(loaded?.syncStatus, SyncStatus.pending);
  });
}
