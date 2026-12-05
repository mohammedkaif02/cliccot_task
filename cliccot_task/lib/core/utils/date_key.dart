import 'package:intl/intl.dart';

abstract final class DateKey {
  static final DateFormat _formatter = DateFormat('yyyy-MM-dd');

  static String fromDateTime(DateTime date) => _formatter.format(date);

  static String today() => fromDateTime(DateTime.now());
}
