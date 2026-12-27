import 'package:binario/core/daily.dart';
import 'package:binario/core/daily_calendar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('months follow each other and know their days', () {
    const december = DailyMonth(2026, 12);
    expect(december.next, const DailyMonth(2027, 1));
    expect(december.next.previous, december);
    expect(december.days, hasLength(31));
    expect(const DailyMonth(2028, 2).days, hasLength(29));
    expect(DailyMonth.of(DailyDay(2026, 12, 31)), december);
    expect(december.compareTo(december.next), isNegative);
  });

  test('the first month counts from the first puzzle', () {
    final days = const DailyMonth(2026, 12).puzzleDays;
    expect(days.first, DailyRules.firstDay);
    expect(days, hasLength(26));
    expect(const DailyMonth(2026, 11).puzzleDays, isEmpty);
    expect(const DailyMonth(2026, 11).isComplete({}), isFalse);
  });

  test('a month is complete with every day solved', () {
    const january = DailyMonth(2027, 1);
    final all = {for (final d in january.days) d.key};
    expect(january.isComplete(all), isTrue);
    expect(january.isComplete({...all}..remove('2027-01-31')), isFalse);
  });
}
