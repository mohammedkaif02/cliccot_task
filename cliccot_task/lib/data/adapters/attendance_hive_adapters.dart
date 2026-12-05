import 'package:cliccot_task/core/constants/hive_boxes.dart';
import 'package:cliccot_task/domain/entities/attendance_record.dart';
import 'package:cliccot_task/domain/entities/attendance_status.dart';
import 'package:cliccot_task/domain/entities/student.dart';
import 'package:cliccot_task/domain/entities/sync_status.dart';
import 'package:hive/hive.dart';

class StudentAdapter extends TypeAdapter<Student> {
  @override
  final int typeId = HiveBoxes.studentTypeId;

  @override
  Student read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return Student(
      id: fields[0] as String,
      rollNumber: fields[1] as int,
      name: fields[2] as String,
    );
  }

  @override
  void write(BinaryWriter writer, Student obj) {
    writer
      ..writeByte(3)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.rollNumber)
      ..writeByte(2)
      ..write(obj.name);
  }
}

class AttendanceStatusAdapter extends TypeAdapter<AttendanceStatus> {
  @override
  final int typeId = HiveBoxes.attendanceStatusTypeId;

  @override
  AttendanceStatus read(BinaryReader reader) =>
      AttendanceStatus.values[reader.readByte()];

  @override
  void write(BinaryWriter writer, AttendanceStatus obj) {
    writer.writeByte(obj.index);
  }
}

class SyncStatusAdapter extends TypeAdapter<SyncStatus> {
  @override
  final int typeId = HiveBoxes.syncStatusTypeId;

  @override
  SyncStatus read(BinaryReader reader) => SyncStatus.values[reader.readByte()];

  @override
  void write(BinaryWriter writer, SyncStatus obj) {
    writer.writeByte(obj.index);
  }
}

class AttendanceRecordAdapter extends TypeAdapter<AttendanceRecord> {
  @override
  final int typeId = HiveBoxes.attendanceRecordTypeId;

  @override
  AttendanceRecord read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };

    final updatedAtMs = fields[9] as int;
    final syncedAtMs = fields[10] as int?;
    final nextRetryAtMs = fields[12] as int?;

    return AttendanceRecord(
      compositeKey: fields[0] as String,
      studentId: fields[1] as String,
      studentName: fields[2] as String,
      rollNumber: fields[3] as int,
      dateKey: fields[4] as String,
      status: fields[5] as AttendanceStatus,
      syncStatus: fields[6] as SyncStatus,
      idempotencyKey: fields[7] as String,
      revision: fields[8] as int,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(updatedAtMs),
      syncedAt: syncedAtMs != null
          ? DateTime.fromMillisecondsSinceEpoch(syncedAtMs)
          : null,
      retryCount: (fields[11] as int?) ?? 0,
      nextRetryAt: nextRetryAtMs != null
          ? DateTime.fromMillisecondsSinceEpoch(nextRetryAtMs)
          : null,
      lastError: fields[13] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, AttendanceRecord obj) {
    writer
      ..writeByte(14)
      ..writeByte(0)
      ..write(obj.compositeKey)
      ..writeByte(1)
      ..write(obj.studentId)
      ..writeByte(2)
      ..write(obj.studentName)
      ..writeByte(3)
      ..write(obj.rollNumber)
      ..writeByte(4)
      ..write(obj.dateKey)
      ..writeByte(5)
      ..write(obj.status)
      ..writeByte(6)
      ..write(obj.syncStatus)
      ..writeByte(7)
      ..write(obj.idempotencyKey)
      ..writeByte(8)
      ..write(obj.revision)
      ..writeByte(9)
      ..write(obj.updatedAt.millisecondsSinceEpoch)
      ..writeByte(10)
      ..write(obj.syncedAt?.millisecondsSinceEpoch)
      ..writeByte(11)
      ..write(obj.retryCount)
      ..writeByte(12)
      ..write(obj.nextRetryAt?.millisecondsSinceEpoch)
      ..writeByte(13)
      ..write(obj.lastError);
  }
}

void registerAttendanceHiveAdapters() {
  if (!Hive.isAdapterRegistered(HiveBoxes.studentTypeId)) {
    Hive.registerAdapter(StudentAdapter());
  }
  if (!Hive.isAdapterRegistered(HiveBoxes.attendanceStatusTypeId)) {
    Hive.registerAdapter(AttendanceStatusAdapter());
  }
  if (!Hive.isAdapterRegistered(HiveBoxes.syncStatusTypeId)) {
    Hive.registerAdapter(SyncStatusAdapter());
  }
  if (!Hive.isAdapterRegistered(HiveBoxes.attendanceRecordTypeId)) {
    Hive.registerAdapter(AttendanceRecordAdapter());
  }
}
