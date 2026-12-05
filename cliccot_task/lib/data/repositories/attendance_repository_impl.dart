import 'package:uuid/uuid.dart';

import 'package:cliccot_task/domain/entities/attendance_record.dart';
import 'package:cliccot_task/domain/entities/attendance_status.dart';
import 'package:cliccot_task/domain/entities/student.dart';
import 'package:cliccot_task/domain/entities/sync_status.dart';
import 'package:cliccot_task/domain/repositories/attendance_repository.dart';
import 'package:cliccot_task/data/datasources/attendance_local_datasource.dart';

class AttendanceRepositoryImpl implements AttendanceRepository {
  AttendanceRepositoryImpl({required this._localDataSource, Uuid? uuid})
    : _uuid = uuid ?? const Uuid();

  final AttendanceLocalDataSource _localDataSource;
  final Uuid _uuid;

  @override
  Future<List<Student>> getStudents() async => _localDataSource.getStudents();

  @override
  Future<Map<String, AttendanceRecord>> getAttendanceForDate(
    String dateKey,
  ) async => _localDataSource.getAttendanceForDate(dateKey);

  @override
  Future<List<AttendanceRecord>> getPendingAndFailedRecords() async =>
      _localDataSource.getPendingAndFailedRecords();

  @override
  Future<List<AttendanceRecord>> getAllRecords() async =>
      _localDataSource.getAllRecords();

  @override
  Future<AttendanceRecord?> getRecordByKey(String compositeKey) async =>
      _localDataSource.getRecordByKey(compositeKey);

  @override
  Future<AttendanceRecord> markAttendance({
    required Student student,
    required String dateKey,
    required AttendanceStatus status,
  }) async {
    final record = _buildUpdatedRecord(
      student: student,
      dateKey: dateKey,
      status: status,
    );
    await _localDataSource.saveRecord(record);
    return record;
  }

  @override
  Future<void> markAllAttendance({
    required List<Student> students,
    required String dateKey,
    required AttendanceStatus status,
  }) async {
    final records = students
        .map(
          (student) => _buildUpdatedRecord(
            student: student,
            dateKey: dateKey,
            status: status,
          ),
        )
        .toList();
    await _localDataSource.saveRecords(records);
  }

  @override
  Future<int> recoverStaleSyncingRecords() =>
      _localDataSource.recoverStaleSyncingRecords();

  @override
  Future<void> saveRecord(AttendanceRecord record) =>
      _localDataSource.saveRecord(record);

  AttendanceRecord _buildUpdatedRecord({
    required Student student,
    required String dateKey,
    required AttendanceStatus status,
  }) {
    final key = AttendanceRecord.buildCompositeKey(
      dateKey: dateKey,
      studentId: student.id,
    );
    final existing = _localDataSource.getRecordByKey(key);

    return AttendanceRecord(
      compositeKey: key,
      studentId: student.id,
      studentName: student.name,
      rollNumber: student.rollNumber,
      dateKey: dateKey,
      status: status,
      syncStatus: SyncStatus.pending,
      idempotencyKey: _uuid.v4(),
      revision: (existing?.revision ?? 0) + 1,
      updatedAt: DateTime.now(),
      syncedAt: null,
      retryCount: 0,
      nextRetryAt: null,
      lastError: null,
    );
  }
}
