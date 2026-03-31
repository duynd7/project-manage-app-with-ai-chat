import 'package:flutter_test/flutter_test.dart';
import 'package:project_manage/widgets/chart_painter.dart';

void main() {
  group('ChartPainter layout helpers', () {
    final start = DateTime(2026, 3, 16);
    final end = DateTime(2026, 4, 13);

    test('dayIndexForDate returns 0 for windowStart', () {
      expect(ChartPainter.dayIndexForDate(DateTime(2026, 3, 16), start, end), 0);
    });

    test('dayIndexForDate returns correct index mid-window', () {
      expect(ChartPainter.dayIndexForDate(DateTime(2026, 3, 23), start, end), 7);
    });

    test('dayIndexForDate returns null for date outside window', () {
      expect(ChartPainter.dayIndexForDate(DateTime(2026, 3, 15), start, end), isNull);
    });

    test('isWeekend returns true for Saturday and Sunday', () {
      expect(ChartPainter.isWeekend(DateTime(2026, 3, 21)), isTrue);  // Saturday
      expect(ChartPainter.isWeekend(DateTime(2026, 3, 22)), isTrue);  // Sunday
      expect(ChartPainter.isWeekend(DateTime(2026, 3, 23)), isFalse); // Monday
    });
  });
}
