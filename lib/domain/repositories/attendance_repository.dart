import 'package:cliccot_task/domain/entities/attendance_record.dart';
import 'package:cliccot_task/domain/entities/attendance_status.dart';
import 'package:cliccot_task/domain/entities/student.dart';

abstract interface class AttendanceRepository {
  Future<List<Student>> getStudents();
  Future<Map<String, AttendanceRecord>> getAttendanceForDate(String dateKey);
  Future<List<AttendanceRecord>> getPendingAndFailedRecords();
  Future<List<AttendanceRecord>> getAllRecords();
  Future<AttendanceRecord?> getRecordByKey(String compositeKey);

  Future<AttendanceRecord> markAttendance({
    required Student student,
    required String dateKey,
    required AttendanceStatus status,
  });

  Future<void> markAllAttendance({
    required List<Student> students,
    required String dateKey,
    required AttendanceStatus status,
  });

  Future<int> recoverStaleSyncingRecords();
  Future<void> saveRecord(AttendanceRecord record);
}
