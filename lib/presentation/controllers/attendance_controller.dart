import 'dart:async';

import 'package:cliccot_task/core/network/connectivity_monitor.dart';
import 'package:cliccot_task/core/utils/date_key.dart';
import 'package:cliccot_task/data/datasources/attendance_remote_datasource.dart';
import 'package:cliccot_task/data/sync/attendance_sync_service.dart';
import 'package:cliccot_task/domain/entities/attendance_record.dart';
import 'package:cliccot_task/domain/entities/attendance_status.dart';
import 'package:cliccot_task/domain/entities/student.dart';
import 'package:cliccot_task/domain/entities/sync_status.dart';
import 'package:cliccot_task/domain/repositories/attendance_repository.dart';
import 'package:flutter/foundation.dart';

enum AttendanceFilter {
  all('All'),
  unmarked('Unmarked'),
  present('Present'),
  absent('Absent'),
  needsSync('Pending / Failed');

  const AttendanceFilter(this.label);

  final String label;
}

class AttendanceController extends ChangeNotifier {
  AttendanceController({
    required this._repository,
    required this._syncService,
    required this._connectivityMonitor,
    required this._remoteDataSource,
    String? initialDateKey,
  }) : _selectedDateKey = initialDateKey ?? DateKey.today();

  final AttendanceRepository _repository;
  final AttendanceSyncService _syncService;
  final ConnectivityMonitor _connectivityMonitor;
  final SimulatedAttendanceRemoteDataSource _remoteDataSource;

  StreamSubscription<bool>? _connectivitySub;

  List<Student> _students = const [];
  Map<String, AttendanceRecord> _recordsByStudentId = const {};
  String _selectedDateKey;
  String _searchQuery = '';
  AttendanceFilter _filter = AttendanceFilter.all;
  bool _isOnline = true;
  bool _isLoading = true;
  SyncPassReport? _lastSyncReport;

  List<Student> get students => _students;
  Map<String, AttendanceRecord> get recordsByStudentId => _recordsByStudentId;
  String get selectedDateKey => _selectedDateKey;
  String get searchQuery => _searchQuery;
  AttendanceFilter get filter => _filter;
  bool get isOnline => _isOnline;
  bool get isSyncing => _syncService.isSyncing;
  bool get isLoading => _isLoading;
  bool get isSimulatedOffline =>
      _connectivityMonitor.simulatedOverride == false;
  SimulatedFailureMode get failureMode => _remoteDataSource.failureMode;
  SyncPassReport? get lastSyncReport => _lastSyncReport;

  int get serverRequestsReceived => _remoteDataSource.totalRequestsReceived;
  int get serverDeduplicatedRequests => _remoteDataSource.deduplicatedRequests;
  List<ServerAttendanceEntry> get serverEntries =>
      _remoteDataSource.serverEntries;

  int get totalStudents => _students.length;

  int get presentCount => _recordsByStudentId.values
      .where((r) => r.status == AttendanceStatus.present)
      .length;

  int get absentCount => _recordsByStudentId.values
      .where((r) => r.status == AttendanceStatus.absent)
      .length;

  int get unmarkedCount => totalStudents - _recordsByStudentId.length;

  int get pendingCount => _recordsByStudentId.values
      .where((r) => r.syncStatus == SyncStatus.pending)
      .length;

  int get syncingCount => _recordsByStudentId.values
      .where((r) => r.syncStatus == SyncStatus.syncing)
      .length;

  int get syncedCount => _recordsByStudentId.values
      .where((r) => r.syncStatus == SyncStatus.synced)
      .length;

  int get failedCount => _recordsByStudentId.values
      .where((r) => r.syncStatus == SyncStatus.failed)
      .length;

  List<Student> get filteredStudents {
    final query = _searchQuery.trim().toLowerCase();
    return _students
        .where((student) {
          if (query.isNotEmpty) {
            final matchesName = student.name.toLowerCase().contains(query);
            final matchesRoll = student.rollNumber.toString().contains(query);
            final matchesId = student.id.toLowerCase().contains(query);
            if (!matchesName && !matchesRoll && !matchesId) return false;
          }

          final record = _recordsByStudentId[student.id];
          return switch (_filter) {
            AttendanceFilter.all => true,
            AttendanceFilter.unmarked => record == null,
            AttendanceFilter.present =>
              record?.status == AttendanceStatus.present,
            AttendanceFilter.absent =>
              record?.status == AttendanceStatus.absent,
            AttendanceFilter.needsSync => record != null && record.needsSync,
          };
        })
        .toList(growable: false);
  }

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    _isOnline = await _connectivityMonitor.isOnline;
    _connectivitySub = _connectivityMonitor.onConnectivityChanged.listen((
      online,
    ) {
      _isOnline = online;
      notifyListeners();
    });

    _students = await _repository.getStudents();
    await reloadRecords();
    await _syncService.initialize();
    await reloadRecords();

    _isLoading = false;
    notifyListeners();
  }

  Future<void> reloadRecords() async {
    _recordsByStudentId = await _repository.getAttendanceForDate(
      _selectedDateKey,
    );
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setFilter(AttendanceFilter filter) {
    _filter = filter;
    notifyListeners();
  }

  Future<void> setDate(DateTime date) async {
    _selectedDateKey = DateKey.fromDateTime(date);
    await reloadRecords();
  }

  Future<void> markStudent(Student student, AttendanceStatus status) async {
    final updated = await _repository.markAttendance(
      student: student,
      dateKey: _selectedDateKey,
      status: status,
    );
    _recordsByStudentId = Map<String, AttendanceRecord>.of(_recordsByStudentId)
      ..[student.id] = updated;
    notifyListeners();

    if (_isOnline) {
      unawaited(syncNow());
    }
  }

  Future<void> markAll(AttendanceStatus status) async {
    await _repository.markAllAttendance(
      students: _students,
      dateKey: _selectedDateKey,
      status: status,
    );
    await reloadRecords();

    if (_isOnline) {
      unawaited(syncNow());
    }
  }

  Future<SyncPassReport> syncNow({bool forceRetryFailed = true}) async {
    final report = await _syncService.syncPendingRecords(
      forceRetryFailed: forceRetryFailed,
    );
    _lastSyncReport = report;
    await reloadRecords();
    return report;
  }

  void toggleSimulatedOffline(bool offline) {
    _connectivityMonitor.setSimulatedOffline(offline ? true : null);
  }

  void setFailureMode(SimulatedFailureMode mode) {
    _remoteDataSource.failureMode = mode;
    notifyListeners();
  }

  Future<List<AttendanceRecord>> getAllStoredRecords() =>
      _repository.getAllRecords();

  @override
  void dispose() {
    _connectivitySub?.cancel();
    super.dispose();
  }
}
