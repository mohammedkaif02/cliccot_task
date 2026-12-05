import 'package:hive/hive.dart';

import 'package:cliccot_task/core/constants/hive_boxes.dart';
import 'package:cliccot_task/domain/entities/attendance_record.dart';
import 'package:cliccot_task/domain/entities/student.dart';
import 'package:cliccot_task/domain/entities/sync_status.dart';

class AttendanceLocalDataSource {
  AttendanceLocalDataSource({
    required this._studentBox,
    required this._attendanceBox,
  });

  final Box<Student> _studentBox;
  final Box<AttendanceRecord> _attendanceBox;

  static Future<AttendanceLocalDataSource> open() async {
    final studentBox = await Hive.openBox<Student>(HiveBoxes.students);
    final attendanceBox = await Hive.openBox<AttendanceRecord>(
      HiveBoxes.attendanceRecords,
    );

    final dataSource = AttendanceLocalDataSource(
      studentBox: studentBox,
      attendanceBox: attendanceBox,
    );
    await dataSource.seedDefaultStudentsIfEmpty();
    return dataSource;
  }

  Future<void> seedDefaultStudentsIfEmpty() async {
    if (_studentBox.isNotEmpty) return;

    final students = _generateFiftyStudents();
    final entries = <String, Student>{for (final s in students) s.id: s};
    await _studentBox.putAll(entries);
    await _studentBox.flush();
  }

  List<Student> getStudents() {
    final list = _studentBox.values.toList()
      ..sort((a, b) => a.rollNumber.compareTo(b.rollNumber));
    return list;
  }

  List<AttendanceRecord> getAllRecords() {
    final list = _attendanceBox.values.toList()
      ..sort((a, b) => a.rollNumber.compareTo(b.rollNumber));
    return list;
  }

  Map<String, AttendanceRecord> getAttendanceForDate(String dateKey) {
    final map = <String, AttendanceRecord>{};
    for (final record in _attendanceBox.values) {
      if (record.dateKey == dateKey) {
        map[record.studentId] = record;
      }
    }
    return map;
  }

  List<AttendanceRecord> getPendingAndFailedRecords() {
    return _attendanceBox.values.where((r) => r.needsSync).toList()
      ..sort((a, b) => a.updatedAt.compareTo(b.updatedAt));
  }

  AttendanceRecord? getRecordByKey(String compositeKey) =>
      _attendanceBox.get(compositeKey);

  Future<void> saveRecord(AttendanceRecord record) async {
    await _attendanceBox.put(record.compositeKey, record);
    await _attendanceBox.flush();
  }

  Future<void> saveRecords(Iterable<AttendanceRecord> records) async {
    final entries = <String, AttendanceRecord>{
      for (final r in records) r.compositeKey: r,
    };
    await _attendanceBox.putAll(entries);
    await _attendanceBox.flush();
  }

  Future<int> recoverStaleSyncingRecords() async {
    final stale = _attendanceBox.values
        .where((r) => r.syncStatus == SyncStatus.syncing)
        .toList();
    if (stale.isEmpty) return 0;

    final recovered = stale
        .map((r) => r.copyWith(syncStatus: SyncStatus.pending))
        .toList();
    await saveRecords(recovered);
    return recovered.length;
  }

  static List<Student> _generateFiftyStudents() {
    const firstNames = <String>[
      'Aarav',
      'Ananya',
      'Vihaan',
      'Diya',
      'Aditya',
      'Ishita',
      'Kabir',
      'Meera',
      'Rohan',
      'Saanvi',
      'Arjun',
      'Kavya',
      'Dev',
      'Nisha',
      'Karan',
      'Priya',
      'Siddharth',
      'Riya',
      'Nikhil',
      'Tanvi',
      'Rahul',
      'Pooja',
      'Vikram',
      'Sneha',
      'Pranav',
    ];
    const lastNames = <String>[
      'Sharma',
      'Patel',
      'Verma',
      'Nair',
      'Reddy',
      'Iyer',
      'Gupta',
      'Joshi',
      'Mehta',
      'Kulkarni',
    ];

    return List<Student>.generate(50, (index) {
      final roll = index + 1;
      final first = firstNames[index % firstNames.length];
      final last = lastNames[(index ~/ firstNames.length) * 5 + (index % 5)];
      final paddedRoll = roll.toString().padLeft(2, '0');
      return Student(
        id: 'STU$paddedRoll',
        rollNumber: roll,
        name: '$first $last',
      );
    });
  }
}
