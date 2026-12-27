import 'daily.dart';

/// One calendar month of daily puzzles.
class DailyMonth implements Comparable<DailyMonth> {
  const DailyMonth(this.year, this.month);

  /// The month [day] is in.
  DailyMonth.of(DailyDay day) : this(day.start.year, day.start.month);

  final int year;

  /// 1-12.
  final int month;

  DailyMonth get next =>
      month == 12 ? DailyMonth(year + 1, 1) : DailyMonth(year, month + 1);

  DailyMonth get previous =>
      month == 1 ? DailyMonth(year - 1, 12) : DailyMonth(year, month - 1);

  /// Every day of the month, in order.
  List<DailyDay> get days {
    final count = DateTime.utc(year, month + 1, 0).day;
    return [for (var d = 1; d <= count; d++) DailyDay(year, month, d)];
  }

  /// The days of the month that had a puzzle (see [DailyRules.firstDay]).
  List<DailyDay> get puzzleDays => [
    for (final day in days)
      if (day.compareTo(DailyRules.firstDay) >= 0) day,
  ];

  /// Whether every puzzle of the month is among [solved] (day keys). The
  /// running month can only be complete on its last day.
  bool isComplete(Set<String> solved) =>
      puzzleDays.isNotEmpty && puzzleDays.every((d) => solved.contains(d.key));

  @override
  int compareTo(DailyMonth other) =>
      year != other.year ? year - other.year : month - other.month;

  @override
  bool operator ==(Object other) =>
      other is DailyMonth && other.year == year && other.month == month;

  @override
  int get hashCode => Object.hash(year, month);
}
