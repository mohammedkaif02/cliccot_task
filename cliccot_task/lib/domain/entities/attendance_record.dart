import 'package:cliccot_task/domain/entities/attendance_status.dart';
import 'package:cliccot_task/domain/entities/sync_status.dart';

class AttendanceRecord {
  const AttendanceRecord({
    required this.compositeKey,
    required this.studentId,
    required this.studentName,
    required this.rollNumber,
    required this.dateKey,
    required this.status,
    required this.syncStatus,
    required this.idempotencyKey,
    required this.revision,
    required this.updatedAt,
    this.syncedAt,
    this.retryCount = 0,
    this.nextRetryAt,
    this.lastError,
  });

  final String compositeKey;
  final String studentId;
  final String studentName;
  final int rollNumber;
  final String dateKey;
  final AttendanceStatus status;
  final SyncStatus syncStatus;

  final String idempotencyKey;

  final int revision;

  final DateTime updatedAt;
  final DateTime? syncedAt;
  final int retryCount;
  final DateTime? nextRetryAt;
  final String? lastError;

  static String buildCompositeKey({
    required String dateKey,
    required String studentId,
  }) => '${dateKey}_$studentId';

  bool get needsSync =>
      syncStatus == SyncStatus.pending || syncStatus == SyncStatus.failed;

  bool isEligibleForRetry(DateTime now) {
    if (syncStatus == SyncStatus.pending) return true;
    if (syncStatus == SyncStatus.failed) {
      return nextRetryAt == null || !now.isBefore(nextRetryAt!);
    }
    return false;
  }

  AttendanceRecord copyWith({
    AttendanceStatus? status,
    SyncStatus? syncStatus,
    String? idempotencyKey,
    int? revision,
    DateTime? updatedAt,
    DateTime? syncedAt,
    bool clearSyncedAt = false,
    int? retryCount,
    DateTime? nextRetryAt,
    bool clearNextRetryAt = false,
    String? lastError,
    bool clearLastError = false,
  }) {
    return AttendanceRecord(
      compositeKey: compositeKey,
      studentId: studentId,
      studentName: studentName,
      rollNumber: rollNumber,
      dateKey: dateKey,
      status: status ?? this.status,
      syncStatus: syncStatus ?? this.syncStatus,
      idempotencyKey: idempotencyKey ?? this.idempotencyKey,
      revision: revision ?? this.revision,
      updatedAt: updatedAt ?? this.updatedAt,
      syncedAt: clearSyncedAt ? null : (syncedAt ?? this.syncedAt),
      retryCount: retryCount ?? this.retryCount,
      nextRetryAt: clearNextRetryAt ? null : (nextRetryAt ?? this.nextRetryAt),
      lastError: clearLastError ? null : (lastError ?? this.lastError),
    );
  }

  Map<String, dynamic> toApiPayload() => <String, dynamic>{
    'compositeKey': compositeKey,
    'studentId': studentId,
    'date': dateKey,
    'status': status.name,
    'idempotencyKey': idempotencyKey,
    'revision': revision,
    'markedAt': updatedAt.toUtc().toIso8601String(),
  };
}
