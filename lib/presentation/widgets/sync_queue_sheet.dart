import 'package:cliccot_task/domain/entities/attendance_record.dart';
import 'package:cliccot_task/presentation/controllers/attendance_controller.dart';
import 'package:flutter/material.dart';

class SyncQueueSheet extends StatelessWidget {
  const SyncQueueSheet({super.key, required this.controller});

  final AttendanceController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollController) {
        return FutureBuilder<List<AttendanceRecord>>(
          future: controller.getAllStoredRecords(),
          builder: (context, snapshot) {
            final records = snapshot.data ?? const <AttendanceRecord>[];
            final serverEntries = controller.serverEntries;

            return Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: [
                      const Icon(Icons.storage_outlined),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Hive Outbox & Server Inspector',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _InfoChip(label: 'Hive Records: ${records.length}'),
                      _InfoChip(
                        label: 'Server Stored: ${serverEntries.length}',
                      ),
                      _InfoChip(
                        label:
                            'API Requests: ${controller.serverRequestsReceived}',
                      ),
                      _InfoChip(
                        label:
                            'Duplicates Prevented: ${controller.serverDeduplicatedRequests}',
                      ),
                    ],
                  ),
                ),
                const Divider(height: 20),
                Expanded(
                  child: records.isEmpty
                      ? const Center(
                          child: Text(
                            'No attendance records persisted in Hive yet.',
                          ),
                        )
                      : ListView.separated(
                          controller: scrollController,
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          itemCount: records.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final r = records[index];
                            final shortKey = r.idempotencyKey.length > 8
                                ? r.idempotencyKey.substring(0, 8)
                                : r.idempotencyKey;
                            return ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                '${r.rollNumber.toString().padLeft(2, '0')}. ${r.studentName} • ${r.status.label}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                              subtitle: Text(
                                'Key: ${r.compositeKey} • rev:${r.revision} • idemp:$shortKey… • retries:${r.retryCount}',
                                style: const TextStyle(fontSize: 11),
                              ),
                              trailing: Text(
                                r.syncStatus.label,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text(label, style: const TextStyle(fontSize: 11)),
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
    );
  }
}
