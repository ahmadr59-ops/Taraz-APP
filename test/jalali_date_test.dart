import 'package:flutter_test/flutter_test.dart';
import 'package:taraz/core/calendar/jalali_date.dart';

void main() {
  group('JalaliDate', () {
    test('leap year detection across 33-year cycle', () {
      expect(JalaliDate.isLeapYear(1403), isTrue);
      expect(JalaliDate.isLeapYear(1404), isFalse);
      expect(JalaliDate.isLeapYear(1408), isTrue);
      expect(JalaliDate.maxDayOfMonth(1403, 12), 30);
      expect(JalaliDate.maxDayOfMonth(1404, 12), 29);
      expect(JalaliDate.maxDayOfMonth(1405, 1), 31);
      expect(JalaliDate.maxDayOfMonth(1405, 7), 30);
    });

    test('Gregorian <-> Jalali roundtrip across known dates and century boundary', () {
      final samples = <DateTime>[
        DateTime(2020, 3, 20), // 1400? Wait: 1399/01/01
        DateTime(2021, 3, 21), // 1400/01/01
        DateTime(2025, 3, 20), // 1403/12/30 (leap)
        DateTime(2025, 3, 21), // 1404/01/01
        DateTime(2026, 12, 17), // 1405/09/26
      ];
      for (final g in samples) {
        final j = JalaliDate.fromDateTime(g);
        final back = j.toDateTime();
        expect(back.year, g.year);
        expect(back.month, g.month);
        expect(back.day, g.day);
      }
      expect(JalaliDate.fromDateTime(DateTime(2025, 3, 20)), const JalaliDate(1403, 12, 30));
      expect(JalaliDate.fromDateTime(DateTime(2025, 3, 21)), const JalaliDate(1404, 1, 1));
    });

    test('addMonths clamps day to month max day', () {
      const start = JalaliDate(1404, 6, 31);
      expect(start.addMonths(1), const JalaliDate(1404, 7, 30));
      expect(start.addMonths(6), const JalaliDate(1404, 12, 29));
      const leapStart = JalaliDate(1403, 11, 30);
      expect(leapStart.addMonths(1), const JalaliDate(1403, 12, 30));
    });
  });
}
