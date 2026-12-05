import 'dart:async';
import 'dart:io';

import 'package:cliccot_task/core/network/connectivity_monitor.dart';
import 'package:cliccot_task/data/adapters/attendance_hive_adapters.dart';
import 'package:cliccot_task/data/datasources/attendance_local_datasource.dart';
import 'package:cliccot_task/data/datasources/attendance_remote_datasource.dart';
import 'package:cliccot_task/data/repositories/attendance_repository_impl.dart';
import 'package:cliccot_task/data/sync/attendance_sync_service.dart';
import 'package:cliccot_task/presentation/controllers/attendance_controller.dart';
import 'package:cliccot_task/presentation/pages/attendance_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

class _TestConnectivityMonitor implements ConnectivityMonitor {
  _TestConnectivityMonitor({bool isOffline = true}) : _isOnline = !isOffline;

  bool _isOnline;
  bool? _simulatedOverride = false;
  final StreamController<bool> _controller = StreamController<bool>.broadcast();

  @override
  bool? get simulatedOverride => _simulatedOverride;

  @override
  void setSimulatedOffline(bool? isOffline) {
    _simulatedOverride = isOffline == null ? null : !isOffline;
    _isOnline = !(isOffline ?? false);
    _controller.add(_isOnline);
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

void main() {
  testWidgets('displays 50 students and allows marking attendance offline', (
    tester,
  ) async {
    late Directory tempDir;
    late AttendanceController controller;
    late AttendanceSyncService syncService;
    late _TestConnectivityMonitor connectivity;

    await tester.runAsync(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'widget_attendance_test_',
      );
      Hive.init(tempDir.path);
      registerAttendanceHiveAdapters();

      final local = await AttendanceLocalDataSource.open();
      final repo = AttendanceRepositoryImpl(localDataSource: local);
      final remote = SimulatedAttendanceRemoteDataSource(
        latency: Duration.zero,
      );
      connectivity = _TestConnectivityMonitor(isOffline: true);

      syncService = AttendanceSyncService(
        repository: repo,
        remoteDataSource: remote,
        connectivityMonitor: connectivity,
        onRecordsUpdated: () => controller.reloadRecords(),
      );
      controller = AttendanceController(
        repository: repo,
        syncService: syncService,
        connectivityMonitor: connectivity,
        remoteDataSource: remote,
      );
      await controller.initialize();
    });

    await tester.pumpWidget(
      MaterialApp(home: AttendancePage(controller: controller)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Classroom Attendance'), findsOneWidget);
    expect(find.textContaining('50 Students'), findsOneWidget);
    expect(
      find.text('Offline (Simulated) • Saving locally to Hive'),
      findsOneWidget,
    );

    await tester.runAsync(() async {
      await tester.tap(find.text('P').first);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();

    expect(controller.presentCount, 1);
    expect(controller.pendingCount, 1);

    await tester.runAsync(() async {
      controller.dispose();
      syncService.dispose();
      connectivity.dispose();
      await Hive.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });
  });
}
