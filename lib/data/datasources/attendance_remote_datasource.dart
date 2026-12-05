import 'dart:math';

import 'package:cliccot_task/domain/entities/attendance_record.dart';

class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.isRetryable = true,
  });

  final String message;
  final int? statusCode;
  final bool isRetryable;

  @override
  String toString() =>
      'ApiException(statusCode: $statusCode, retryable: $isRetryable, message: $message)';
}

class RemoteSyncResult {
  const RemoteSyncResult({
    required this.compositeKey,
    required this.idempotencyKey,
    required this.deduplicated,
    required this.serverTimestamp,
  });

  final String compositeKey;
  final String idempotencyKey;
  final bool deduplicated;
  final DateTime serverTimestamp;
}

abstract interface class AttendanceRemoteDataSource {
  Future<RemoteSyncResult> submitAttendance(AttendanceRecord record);
}

enum SimulatedFailureMode {
  none('Healthy Server'),
  intermittent('Intermittent 503 (~35% fail)'),
  alwaysFail('Server Down (500)');

  const SimulatedFailureMode(this.label);

  final String label;
}

class ServerAttendanceEntry {
  const ServerAttendanceEntry({
    required this.compositeKey,
    required this.studentId,
    required this.dateKey,
    required this.status,
    required this.idempotencyKey,
    required this.revision,
    required this.receivedAt,
  });

  final String compositeKey;
  final String studentId;
  final String dateKey;
  final String status;
  final String idempotencyKey;
  final int revision;
  final DateTime receivedAt;
}

class SimulatedAttendanceRemoteDataSource
    implements AttendanceRemoteDataSource {
  SimulatedAttendanceRemoteDataSource({
    this._latency = const Duration(milliseconds: 120),
    Random? random,
  }) : _random = random ?? Random();

  final Duration _latency;
  final Random _random;

  SimulatedFailureMode failureMode = SimulatedFailureMode.none;

  final Set<String> _processedIdempotencyKeys = <String>{};
  final Map<String, ServerAttendanceEntry> _serverDatabase =
      <String, ServerAttendanceEntry>{};

  int _totalRequestsReceived = 0;
  int _deduplicatedRequests = 0;

  int get totalRequestsReceived => _totalRequestsReceived;
  int get deduplicatedRequests => _deduplicatedRequests;
  List<ServerAttendanceEntry> get serverEntries =>
      _serverDatabase.values.toList(growable: false);

  @override
  Future<RemoteSyncResult> submitAttendance(AttendanceRecord record) async {
    _totalRequestsReceived++;

    if (_latency > Duration.zero) {
      await Future<void>.delayed(_latency);
    }

    if (failureMode == SimulatedFailureMode.alwaysFail) {
      throw const ApiException(
        statusCode: 500,
        message: 'Simulated 500 Internal Server Error',
        isRetryable: true,
      );
    }

    if (failureMode == SimulatedFailureMode.intermittent &&
        _random.nextDouble() < 0.35) {
      throw const ApiException(
        statusCode: 503,
        message: 'Simulated 503 Service Temporarily Unavailable',
        isRetryable: true,
      );
    }

    if (_processedIdempotencyKeys.contains(record.idempotencyKey)) {
      _deduplicatedRequests++;
      return RemoteSyncResult(
        compositeKey: record.compositeKey,
        idempotencyKey: record.idempotencyKey,
        deduplicated: true,
        serverTimestamp: DateTime.now().toUtc(),
      );
    }

    _processedIdempotencyKeys.add(record.idempotencyKey);
    final now = DateTime.now().toUtc();
    _serverDatabase[record.compositeKey] = ServerAttendanceEntry(
      compositeKey: record.compositeKey,
      studentId: record.studentId,
      dateKey: record.dateKey,
      status: record.status.name,
      idempotencyKey: record.idempotencyKey,
      revision: record.revision,
      receivedAt: now,
    );

    return RemoteSyncResult(
      compositeKey: record.compositeKey,
      idempotencyKey: record.idempotencyKey,
      deduplicated: false,
      serverTimestamp: now,
    );
  }
}
