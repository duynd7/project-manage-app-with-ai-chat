import 'package:flutter_test/flutter_test.dart';
import 'package:project_manage/models/days_off.dart';

void main() {
  group('DaysOff', () {
    test('containsDate returns true for a matching date', () {
      final daysOff = DaysOff(
        resourceId: 'res_1',
        dates: [DateTime(2026, 3, 25), DateTime(2026, 3, 26)],
      );
      expect(daysOff.containsDate(DateTime(2026, 3, 25, 9, 0)), isTrue);
    });

    test('containsDate ignores time component', () {
      final daysOff = DaysOff(
        resourceId: 'res_1',
        dates: [DateTime(2026, 4, 1)],
      );
      expect(daysOff.containsDate(DateTime(2026, 4, 1, 23, 59)), isTrue);
      expect(daysOff.containsDate(DateTime(2026, 4, 2)), isFalse);
    });

    test('datesInRange returns only dates within window', () {
      final daysOff = DaysOff(
        resourceId: 'res_1',
        dates: [
          DateTime(2026, 3, 20),
          DateTime(2026, 3, 25),
          DateTime(2026, 4, 5),
        ],
      );
      final result = daysOff.datesInRange(
        DateTime(2026, 3, 23),
        DateTime(2026, 3, 30),
      );
      expect(result, [DateTime(2026, 3, 25)]);
    });
  });
}
