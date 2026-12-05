import 'dart:async';
import 'dart:math';

import 'package:cliccot_task/core/network/connectivity_monitor.dart';
import 'package:cliccot_task/domain/entities/attendance_record.dart';
import 'package:cliccot_task/domain/entities/sync_status.dart';
import 'package:cliccot_task/domain/repositories/attendance_repository.dart';
import 'package:cliccot_task/data/datasources/attendance_remote_datasource.dart';

class SyncPassReport {
  const SyncPassReport({
    required this.attempted,
    required this.succeeded,
    required this.failed,
    required this.deduplicated,
    required this.skippedOffline,
  });

  final int attempted;
  final int succeeded;
  final int failed;
  final int deduplicated;
  final bool skippedOffline;
}

class AttendanceSyncService {
  AttendanceSyncService({
    required this._repository,
    required this._remoteDataSource,
    required this._connectivityMonitor,
    this.maxRetries = 5,
    this.baseBackoff = const Duration(seconds: 2),
    this.maxBackoff = const Duration(seconds: 60),
    Random? random,
    this._onRecordsUpdated,
  }) : _random = random ?? Random();

  final AttendanceRepository _repository;
  final AttendanceRemoteDataSource _remoteDataSource;
  final ConnectivityMonitor _connectivityMonitor;
  final int maxRetries;
  final Duration baseBackoff;
  final Duration maxBackoff;
  final Random _random;
  final void Function()? _onRecordsUpdated;

  StreamSubscription<bool>? _connectivitySubscription;
  Timer? _retryTimer;
  final Set<String> _inFlightKeys = <String>{};

  bool _isSyncing = false;
  bool _pendingFollowUpPass = false;
  bool _disposed = false;

  bool get isSyncing => _isSyncing;

  Future<void> initialize() async {
    await _repository.recoverStaleSyncingRecords();
    _onRecordsUpdated?.call();

    _connectivitySubscription = _connectivityMonitor.onConnectivityChanged
        .listen((isOnline) {
          if (isOnline) {
            unawaited(syncPendingRecords(forceRetryFailed: true));
          }
        });

    if (await _connectivityMonitor.isOnline) {
      await syncPendingRecords(forceRetryFailed: true);
    }
  }

  Future<SyncPassReport> syncPendingRecords({
    bool forceRetryFailed = false,
  }) async {
    if (_disposed) {
      return const SyncPassReport(
        attempted: 0,
        succeeded: 0,
        failed: 0,
        deduplicated: 0,
        skippedOffline: true,
      );
    }

    if (_isSyncing) {
      _pendingFollowUpPass = true;
      return const SyncPassReport(
        attempted: 0,
        succeeded: 0,
        failed: 0,
        deduplicated: 0,
        skippedOffline: false,
      );
    }

    final isOnline = await _connectivityMonitor.isOnline;
    if (!isOnline) {
      return const SyncPassReport(
        attempted: 0,
        succeeded: 0,
        failed: 0,
        deduplicated: 0,
        skippedOffline: true,
      );
    }

    _isSyncing = true;
    _retryTimer?.cancel();
    _onRecordsUpdated?.call();

    int attempted = 0;
    int succeeded = 0;
    int failed = 0;
    int deduplicated = 0;

    try {
      final now = DateTime.now();
      final candidates = await _repository.getPendingAndFailedRecords();
      final eligible = candidates.where((record) {
        if (_inFlightKeys.contains(record.compositeKey)) return false;
        if (record.syncStatus == SyncStatus.pending) return true;
        if (record.syncStatus == SyncStatus.failed) {
          if (record.retryCount >= maxRetries && !forceRetryFailed) {
            return false;
          }
          return forceRetryFailed || record.isEligibleForRetry(now);
        }
        return false;
      }).toList();

      for (final snapshot in eligible) {
        if (_disposed) break;
        if (!await _connectivityMonitor.isOnline) break;

        attempted++;
        final outcome = await _syncSingleRecord(snapshot);
        switch (outcome) {
          case _SingleSyncOutcome.succeeded:
            succeeded++;
          case _SingleSyncOutcome.deduplicated:
            succeeded++;
            deduplicated++;
          case _SingleSyncOutcome.failed:
            failed++;
          case _SingleSyncOutcome.skipped:
            break;
        }
      }
    } finally {
      _isSyncing = false;
      _onRecordsUpdated?.call();
      await _scheduleNextRetryIfNeeded();

      if (_pendingFollowUpPass && !_disposed) {
        _pendingFollowUpPass = false;
        unawaited(syncPendingRecords());
      }
    }

    return SyncPassReport(
      attempted: attempted,
      succeeded: succeeded,
      failed: failed,
      deduplicated: deduplicated,
      skippedOffline: false,
    );
  }

  Future<_SingleSyncOutcome> _syncSingleRecord(
    AttendanceRecord snapshot,
  ) async {
    final key = snapshot.compositeKey;
    if (_inFlightKeys.contains(key)) {
      return _SingleSyncOutcome.skipped;
    }

    _inFlightKeys.add(key);
    try {
      final syncingRecord = snapshot.copyWith(
        syncStatus: SyncStatus.syncing,
        clearLastError: true,
      );
      await _repository.saveRecord(syncingRecord);
      _onRecordsUpdated?.call();

      final result = await _remoteDataSource.submitAttendance(syncingRecord);

      final latest = await _repository.getRecordByKey(key);
      if (latest != null && latest.revision != snapshot.revision) {
        return _SingleSyncOutcome.skipped;
      }

      final syncedRecord = syncingRecord.copyWith(
        syncStatus: SyncStatus.synced,
        syncedAt: result.serverTimestamp.toLocal(),
        clearNextRetryAt: true,
        clearLastError: true,
      );
      await _repository.saveRecord(syncedRecord);
      _onRecordsUpdated?.call();

      return result.deduplicated
          ? _SingleSyncOutcome.deduplicated
          : _SingleSyncOutcome.succeeded;
    } on ApiException catch (e) {
      await _handleRecordFailure(
        snapshot,
        e.message,
        isRetryable: e.isRetryable,
      );
      return _SingleSyncOutcome.failed;
    } catch (e) {
      await _handleRecordFailure(snapshot, e.toString(), isRetryable: true);
      return _SingleSyncOutcome.failed;
    } finally {
      _inFlightKeys.remove(key);
    }
  }

  Future<void> _handleRecordFailure(
    AttendanceRecord snapshot,
    String errorMessage, {
    required bool isRetryable,
  }) async {
    final latest = await _repository.getRecordByKey(snapshot.compositeKey);
    if (latest != null && latest.revision != snapshot.revision) {
      return;
    }

    final nextRetryCount = snapshot.retryCount + 1;
    final DateTime? nextRetryAt = isRetryable && nextRetryCount < maxRetries
        ? DateTime.now().add(_computeBackoff(nextRetryCount))
        : null;

    final failedRecord = snapshot.copyWith(
      syncStatus: SyncStatus.failed,
      retryCount: nextRetryCount,
      nextRetryAt: nextRetryAt,
      clearNextRetryAt: nextRetryAt == null,
      lastError: errorMessage,
    );
    await _repository.saveRecord(failedRecord);
    _onRecordsUpdated?.call();
  }

  Duration _computeBackoff(int retryCount) {
    final multiplier = 1 << (retryCount - 1).clamp(0, 10);
    final rawMs = baseBackoff.inMilliseconds * multiplier;
    final cappedMs = min(rawMs, maxBackoff.inMilliseconds);
    final jitterMs = _random.nextInt(500);
    return Duration(milliseconds: cappedMs + jitterMs);
  }

  Future<void> _scheduleNextRetryIfNeeded() async {
    if (_disposed) return;
    _retryTimer?.cancel();

    final pending = await _repository.getPendingAndFailedRecords();
    final retryableTimes = pending
        .where(
          (r) =>
              r.syncStatus == SyncStatus.failed &&
              r.retryCount < maxRetries &&
              r.nextRetryAt != null,
        )
        .map((r) => r.nextRetryAt!)
        .toList();

    if (retryableTimes.isEmpty) return;

    retryableTimes.sort();
    final earliest = retryableTimes.first;
    final delay = earliest.difference(DateTime.now());
    final effectiveDelay = delay.isNegative
        ? const Duration(milliseconds: 250)
        : delay;

    _retryTimer = Timer(effectiveDelay, () {
      if (!_disposed) {
        unawaited(syncPendingRecords());
      }
    });
  }

  void dispose() {
    _disposed = true;
    _retryTimer?.cancel();
    _connectivitySubscription?.cancel();
  }
}

enum _SingleSyncOutcome { succeeded, deduplicated, failed, skipped }
