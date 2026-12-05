import 'package:cliccot_task/domain/entities/attendance_record.dart';
import 'package:cliccot_task/domain/entities/attendance_status.dart';
import 'package:cliccot_task/domain/entities/student.dart';
import 'package:cliccot_task/domain/entities/sync_status.dart';
import 'package:flutter/material.dart';

class StudentAttendanceTile extends StatelessWidget {
  const StudentAttendanceTile({
    super.key,
    required this.student,
    required this.record,
    required this.onMark,
  });

  final Student student;
  final AttendanceRecord? record;
  final ValueChanged<AttendanceStatus> onMark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentStatus = record?.status;
    final syncStatus = record?.syncStatus;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: theme.colorScheme.primaryContainer,
              child: Text(
                student.rollNumber.toString().padLeft(2, '0'),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    student.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Text(
                        student.id,
                        style: TextStyle(
                          fontSize: 11,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (syncStatus != null) ...[
                        const SizedBox(width: 8),
                        _SyncStatusChip(record: record!),
                      ],
                    ],
                  ),
                  if (record?.syncStatus == SyncStatus.failed &&
                      record?.lastError != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      'Retry #${record!.retryCount}: ${record!.lastError}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.red.shade700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            SegmentedButton<AttendanceStatus>(
              emptySelectionAllowed: true,
              showSelectedIcon: false,
              style: ButtonStyle(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: WidgetStateProperty.all(
                  const EdgeInsets.symmetric(horizontal: 10),
                ),
              ),
              segments: const [
                ButtonSegment<AttendanceStatus>(
                  value: AttendanceStatus.present,
                  label: Text(
                    'P',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                ButtonSegment<AttendanceStatus>(
                  value: AttendanceStatus.absent,
                  label: Text(
                    'A',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
              selected: currentStatus != null
                  ? {currentStatus}
                  : <AttendanceStatus>{},
              onSelectionChanged: (selection) {
                if (selection.isNotEmpty) {
                  onMark(selection.first);
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SyncStatusChip extends StatelessWidget {
  const _SyncStatusChip({required this.record});

  final AttendanceRecord record;

  @override
  Widget build(BuildContext context) {
    final (
      Color color,
      IconData icon,
      String label,
    ) = switch (record.syncStatus) {
      SyncStatus.pending => (Colors.amber.shade800, Icons.schedule, 'Pending'),
      SyncStatus.syncing => (Colors.blue.shade700, Icons.sync, 'Syncing'),
      SyncStatus.synced => (
        Colors.green.shade700,
        Icons.cloud_done_outlined,
        'Synced',
      ),
      SyncStatus.failed => (
        Colors.red.shade700,
        Icons.error_outline,
        'Failed (${record.retryCount})',
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
