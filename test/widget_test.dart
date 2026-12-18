import 'package:flutter_test/flutter_test.dart';
import 'package:church_member_manager/main.dart';

void main() {
  group('dateLabel', () {
    test('handles empty value', () {
      expect(dateLabel(null), 'Not set');
      expect(dateLabel(''), 'Not set');
    });
    test('formats valid dates and leaves other text alone', () {
      expect(dateLabel('2026-12-11'), '11 Dec 2026');
      expect(dateLabel('not a date'), 'not a date');
    });
  });

  group('parseIsoDate', () {
    test('accepts real dates only', () {
      expect(parseIsoDate('2024-02-29'), isNotNull);
      expect(parseIsoDate('2023-02-30'), isNull);
      expect(parseIsoDate('11/12/2026'), isNull);
      expect(parseIsoDate(null), isNull);
    });
  });

  group('daysUntilNext', () {
    final now = DateTime(2026, 12, 11);
    test('today, later this year and next year', () {
      expect(daysUntilNext('2000-12-11', now), 0);
      expect(daysUntilNext('2000-12-25', now), 14);
      expect(daysUntilNext('2000-12-10', now), 364);
      expect(daysUntilNext('garbage', now), isNull);
    });
  });

  group('upcomingByDate', () {
    test('sorts by soonest yearly occurrence and drops invalid dates', () {
      final rows = <Map<String, Object?>>[
        {'name': 'late', 'd': '1990-12-30'},
        {'name': 'bad', 'd': 'oops'},
        {'name': 'soon', 'd': '1985-01-01'},
      ];
      final out = upcomingByDate(rows, 'd');
      expect(out.length, 2);
      expect(out.map((r) => r['name']).toSet(), {'late', 'soon'});
      expect((out.first['_days'] as int) <= (out.last['_days'] as int), isTrue);
    });
  });

  group('money', () {
    test('formats with thousands separator and currency', () {
      expect(money(1234.5, 'USD'), 'USD 1,234.5');
      expect(money(null), 'PKR 0');
    });
  });

  group('csvSafe', () {
    test('neutralises spreadsheet formulas but keeps phone numbers', () {
      expect(csvSafe('=1+1'), "'=1+1");
      expect(csvSafe('@cmd'), "'@cmd");
      expect(csvSafe('-Admin'), "'-Admin");
      expect(csvSafe('+923001234567'), '+923001234567');
      expect(csvSafe('Plain name'), 'Plain name');
      expect(csvSafe(null), '');
    });
  });
}
