import 'package:flutter/material.dart';

class SummaryHeader extends StatelessWidget {
  const SummaryHeader({
    super.key,
    required this.totalStudents,
    required this.presentCount,
    required this.absentCount,
    required this.unmarkedCount,
    required this.pendingCount,
    required this.syncedCount,
    required this.failedCount,
    required this.isOnline,
    required this.isSyncing,
    required this.onSyncNow,
  });

  final int totalStudents;
  final int presentCount;
  final int absentCount;
  final int unmarkedCount;
  final int pendingCount;
  final int syncedCount;
  final int failedCount;
  final bool isOnline;
  final bool isSyncing;
  final VoidCallback onSyncNow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasUnsynced = pendingCount > 0 || failedCount > 0;

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      elevation: 0,
      color: theme.colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                _StatPill(
                  label: 'Present',
                  count: presentCount,
                  color: Colors.green.shade700,
                ),
                const SizedBox(width: 8),
                _StatPill(
                  label: 'Absent',
                  count: absentCount,
                  color: Colors.red.shade700,
                ),
                const SizedBox(width: 8),
                _StatPill(
                  label: 'Unmarked',
                  count: unmarkedCount,
                  color: Colors.grey.shade700,
                ),
              ],
            ),
            const Divider(height: 18),
            Row(
              children: [
                _SyncBadge(
                  icon: Icons.schedule,
                  label: '$pendingCount Pending',
                  color: Colors.amber.shade800,
                ),
                const SizedBox(width: 10),
                _SyncBadge(
                  icon: Icons.check_circle_outline,
                  label: '$syncedCount Synced',
                  color: Colors.green.shade700,
                ),
                const SizedBox(width: 10),
                _SyncBadge(
                  icon: Icons.error_outline,
                  label: '$failedCount Failed',
                  color: failedCount > 0
                      ? Colors.red.shade700
                      : Colors.grey.shade600,
                ),
                const Spacer(),
                FilledButton.tonalIcon(
                  onPressed: isOnline && !isSyncing && hasUnsynced
                      ? onSyncNow
                      : null,
                  icon: Icon(
                    failedCount > 0
                        ? Icons.refresh
                        : Icons.cloud_upload_outlined,
                    size: 16,
                  ),
                  label: Text(
                    failedCount > 0 ? 'Retry Failed' : 'Sync Now',
                    style: const TextStyle(fontSize: 12),
                  ),
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SyncBadge extends StatelessWidget {
  const _SyncBadge({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}
