import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'core/network/connectivity_monitor.dart';
import 'data/adapters/attendance_hive_adapters.dart';
import 'data/datasources/attendance_local_datasource.dart';
import 'data/datasources/attendance_remote_datasource.dart';
import 'data/repositories/attendance_repository_impl.dart';
import 'data/sync/attendance_sync_service.dart';
import 'presentation/controllers/attendance_controller.dart';
import 'presentation/pages/attendance_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Hive.initFlutter();
  registerAttendanceHiveAdapters();

  final localDataSource = await AttendanceLocalDataSource.open();
  final repository = AttendanceRepositoryImpl(localDataSource: localDataSource);
  final remoteDataSource = SimulatedAttendanceRemoteDataSource();
  final connectivityMonitor = AppConnectivityMonitor();

  late final AttendanceController controller;
  final syncService = AttendanceSyncService(
    repository: repository,
    remoteDataSource: remoteDataSource,
    connectivityMonitor: connectivityMonitor,
    onRecordsUpdated: () => controller.reloadRecords(),
  );

  controller = AttendanceController(
    repository: repository,
    syncService: syncService,
    connectivityMonitor: connectivityMonitor,
    remoteDataSource: remoteDataSource,
  );

  await controller.initialize();

  runApp(
    OfflineAttendanceApp(
      controller: controller,
      syncService: syncService,
      connectivityMonitor: connectivityMonitor,
    ),
  );
}

class OfflineAttendanceApp extends StatefulWidget {
  const OfflineAttendanceApp({
    super.key,
    required this.controller,
    required this.syncService,
    required this.connectivityMonitor,
  });

  final AttendanceController controller;
  final AttendanceSyncService syncService;
  final AppConnectivityMonitor connectivityMonitor;

  @override
  State<OfflineAttendanceApp> createState() => _OfflineAttendanceAppState();
}

class _OfflineAttendanceAppState extends State<OfflineAttendanceApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.syncService.syncPendingRecords();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.dispose();
    widget.syncService.dispose();
    widget.connectivityMonitor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Offline Attendance',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: AttendancePage(controller: widget.controller),
    );
  }
}
