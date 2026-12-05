import 'package:cliccot_task/domain/entities/attendance_status.dart';
import 'package:cliccot_task/presentation/controllers/attendance_controller.dart';
import 'package:cliccot_task/presentation/widgets/connectivity_banner.dart';
import 'package:cliccot_task/presentation/widgets/student_attendance_tile.dart';
import 'package:cliccot_task/presentation/widgets/summary_header.dart';
import 'package:cliccot_task/presentation/widgets/sync_queue_sheet.dart';
import 'package:flutter/material.dart';

class AttendancePage extends StatelessWidget {
  const AttendancePage({super.key, required this.controller});

  final AttendanceController controller;

  Future<void> _pickDate(BuildContext context) async {
    final initial =
        DateTime.tryParse(controller.selectedDateKey) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      await controller.setDate(picked);
    }
  }

  void _openInspector(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SyncQueueSheet(controller: controller),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final filtered = controller.filteredStudents;

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Classroom Attendance',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                Text(
                  'Date: ${controller.selectedDateKey} • ${controller.totalStudents} Students',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Select Date',
                icon: const Icon(Icons.calendar_today_outlined),
                onPressed: () => _pickDate(context),
              ),
              IconButton(
                tooltip: 'Inspect Hive & Server Sync Queue',
                icon: const Icon(Icons.storage_outlined),
                onPressed: () => _openInspector(context),
              ),
              PopupMenuButton<AttendanceStatus>(
                tooltip: 'Bulk Actions',
                onSelected: controller.markAll,
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: AttendanceStatus.present,
                    child: Text('Mark All Present (50)'),
                  ),
                  PopupMenuItem(
                    value: AttendanceStatus.absent,
                    child: Text('Mark All Absent (50)'),
                  ),
                ],
              ),
            ],
          ),
          body: controller.isLoading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    ConnectivityBanner(
                      isOnline: controller.isOnline,
                      isSyncing: controller.isSyncing,
                      isSimulatedOffline: controller.isSimulatedOffline,
                      failureMode: controller.failureMode,
                      onToggleSimulatedOffline:
                          controller.toggleSimulatedOffline,
                      onFailureModeChanged: controller.setFailureMode,
                    ),
                    SummaryHeader(
                      totalStudents: controller.totalStudents,
                      presentCount: controller.presentCount,
                      absentCount: controller.absentCount,
                      unmarkedCount: controller.unmarkedCount,
                      pendingCount: controller.pendingCount,
                      syncedCount: controller.syncedCount,
                      failedCount: controller.failedCount,
                      isOnline: controller.isOnline,
                      isSyncing: controller.isSyncing,
                      onSyncNow: () => controller.syncNow(),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: TextField(
                        decoration: InputDecoration(
                          hintText: 'Search by name, roll no, or ID...',
                          prefixIcon: const Icon(Icons.search, size: 20),
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onChanged: controller.setSearchQuery,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 38,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        itemCount: AttendanceFilter.values.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 6),
                        itemBuilder: (context, index) {
                          final filter = AttendanceFilter.values[index];
                          final selected = controller.filter == filter;
                          return FilterChip(
                            label: Text(
                              filter.label,
                              style: const TextStyle(fontSize: 12),
                            ),
                            selected: selected,
                            onSelected: (_) => controller.setFilter(filter),
                            visualDensity: VisualDensity.compact,
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 6),
                    Expanded(
                      child: filtered.isEmpty
                          ? const Center(
                              child: Text('No students match this filter.'),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.only(bottom: 24),
                              itemCount: filtered.length,
                              itemBuilder: (context, index) {
                                final student = filtered[index];
                                final record =
                                    controller.recordsByStudentId[student.id];
                                return StudentAttendanceTile(
                                  key: ValueKey(student.id),
                                  student: student,
                                  record: record,
                                  onMark: (status) =>
                                      controller.markStudent(student, status),
                                );
                              },
                            ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}
