import 'package:hive/hive.dart';

part 'days_off.g.dart';

@HiveType(typeId: 7)
class DaysOff extends HiveObject {
  @HiveField(0)
  String resourceId;

  @HiveField(1)
  List<DateTime> dates;

  DaysOff({required this.resourceId, required this.dates});

  /// Returns true if [date] (ignoring time) is in the days-off list.
  bool containsDate(DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    return dates.any((o) => DateTime(o.year, o.month, o.day) == d);
  }

  /// Returns dates that fall within [start]..[end] inclusive (date only).
  List<DateTime> datesInRange(DateTime start, DateTime end) {
    final s = DateTime(start.year, start.month, start.day);
    final e = DateTime(end.year, end.month, end.day);
    return dates.where((d) {
      final day = DateTime(d.year, d.month, d.day);
      return !day.isBefore(s) && !day.isAfter(e);
    }).toList();
  }
}
