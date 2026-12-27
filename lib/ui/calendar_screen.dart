import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/daily.dart';
import '../core/daily_calendar.dart';
import '../core/model.dart';
import '../game/daily_controller.dart';
import '../game/daily_service.dart';
import '../game/free_game.dart';
import '../game/progress.dart';
import 'app.dart';
import 'daily_ui.dart';
import 'game_screen.dart';
import 'l10n.dart';
import 'sound.dart';
import 'theme/app_colors.dart';
import 'theme/app_theme.dart';
import 'widgets/glass.dart';
import 'widgets/symbol_view.dart';

/// The daily puzzles month by month: a star for a day solved on time, a moon
/// for one solved later. A tap plays an earlier day for fun (no streak,
/// leaderboard or prize) or opens today's daily. A month with every day
/// solved gets a medal.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  late DailyMonth _month = DailyMonth.of(_today);

  DailyDay get _today => ref.read(dailyProvider.notifier).today;

  @override
  void initState() {
    super.initState();
    unawaited(
      Future.microtask(() {
        if (mounted) ref.read(dailyProvider.notifier).syncCalendar();
      }),
    );
  }

  void _show(DailyMonth month) {
    playSfx(ref, Sfx.click);
    setState(() => _month = month);
  }

  Future<void> _open(DailyDay day) async {
    if (day == _today) return openDaily(context, ref);
    playSfx(ref, Sfx.click);
    final navigator = Navigator.of(context);
    if (!await _showPastDayDialog(context, day) || !mounted) return;
    try {
      final puzzle = await withProgress(
        context,
        () => ref.read(dailyProvider.notifier).pastPuzzle(day),
      );
      if (!mounted) return;
      ref.read(freeGameProvider.notifier).beginDaily(puzzle);
      await navigator.push(fadeRoute<void>(const GameScreen(free: true)));
    } on DailyException catch (e) {
      if (mounted) await showDailyProblem(context, e.problem, e.detail);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final today = _today;
    final progress = ref.watch(progressProvider);
    final solved = {...progress.solvedDays, ...progress.lateDays};
    final first = DailyMonth.of(DailyRules.firstDay);
    final last = DailyMonth.of(today);
    final days = _month.puzzleDays;
    final done = days.where((d) => solved.contains(d.key)).length;
    final complete = _month.isComplete(solved);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Row(
                  children: [
                    IconButton(
                      key: const ValueKey('calendar-back'),
                      tooltip: context.s.back,
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: Icon(Icons.chevron_left, color: c.textMuted),
                    ),
                    Expanded(
                      child: Text(
                        context.s.upper(context.s.calendar),
                        textAlign: TextAlign.center,
                        style: AppTheme.text(
                          size: 18,
                          weight: 300,
                          spacing: 0.15,
                          color: c.textStrong,
                        ),
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  context.s.calendarNote,
                  textAlign: TextAlign.center,
                  style: AppTheme.text(size: 12, color: c.textMuted),
                ),
                const SizedBox(height: 16),
                GlassCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          IconButton(
                            key: const ValueKey('calendar-previous'),
                            onPressed: _month.compareTo(first) > 0
                                ? () => _show(_month.previous)
                                : null,
                            icon: const Icon(Icons.chevron_left),
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    MaterialLocalizations.of(context)
                                        .formatMonthYear(
                                          DateTime(_month.year, _month.month),
                                        ),
                                    key: const ValueKey('calendar-month'),
                                    style: AppTheme.text(
                                      size: 16,
                                      weight: 500,
                                      color: c.textStrong,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '$done / ${days.length}',
                                  key: const ValueKey('calendar-count'),
                                  style: AppTheme.monoText(
                                    size: 13,
                                    color: complete ? c.amber : c.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            key: const ValueKey('calendar-next'),
                            onPressed: _month.compareTo(last) < 0
                                ? () => _show(_month.next)
                                : null,
                            icon: const Icon(Icons.chevron_right),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _MonthGrid(
                        month: _month,
                        today: today,
                        onTime: progress.solvedDays,
                        late: progress.lateDays,
                        onTap: _open,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (complete)
                  MonthMedal(key: const ValueKey('calendar-medal'))
                else
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 20,
                    runSpacing: 8,
                    children: [
                      _Legend(CellSymbol.star, context.s.calendarOnDay),
                      _Legend(CellSymbol.moon, context.s.calendarLate),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Month complete!" with a medal.
class MonthMedal extends StatelessWidget {
  const MonthMedal({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.workspace_premium, color: c.amber, size: 28),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            context.s.monthComplete,
            style: AppTheme.text(size: 16, weight: 500, color: c.amber),
          ),
        ),
      ],
    );
  }
}

/// What a symbol on the calendar means.
class _Legend extends StatelessWidget {
  const _Legend(this.symbol, this.text);

  final CellSymbol symbol;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox.square(dimension: 20, child: SymbolView(symbol, scale: 0.8)),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          text,
          style: AppTheme.text(size: 13, color: context.colors.textMuted),
        ),
      ),
    ],
  );
}

/// The weeks of a month, starting on the language's first day of the week.
class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.today,
    required this.onTime,
    required this.late,
    required this.onTap,
  });

  final DailyMonth month;
  final DailyDay today;
  final Set<String> onTime;
  final Set<String> late;
  final void Function(DailyDay day) onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final locale = MaterialLocalizations.of(context);
    final firstWeekday = locale.firstDayOfWeekIndex; // 0 = Sunday
    final days = month.days;
    final blanks = (days.first.start.weekday % 7 - firstWeekday) % 7;
    final cells = <Widget>[
      for (var i = 0; i < 7; i++)
        Center(
          child: Text(
            locale.narrowWeekdays[(firstWeekday + i) % 7],
            style: AppTheme.text(size: 12, color: c.textMuted),
          ),
        ),
      for (var i = 0; i < blanks; i++) const SizedBox.shrink(),
      for (final day in days) _cell(context, day),
    ];
    return GridView.count(
      crossAxisCount: 7,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      children: cells,
    );
  }

  Widget _cell(BuildContext context, DailyDay day) {
    final c = context.colors;
    final playable =
        day.compareTo(today) <= 0 && day.compareTo(DailyRules.firstDay) >= 0;
    final symbol = onTime.contains(day.key)
        ? CellSymbol.star
        : late.contains(day.key)
        ? CellSymbol.moon
        : null;
    final number = Text(
      '${day.start.day}',
      style: AppTheme.monoText(
        size: symbol == null ? 14 : 9,
        color: playable ? c.text : c.textMuted.withValues(alpha: 0.4),
      ),
    );
    return Semantics(
      button: playable,
      child: InkWell(
        key: ValueKey('day-${day.key}'),
        borderRadius: BorderRadius.circular(10),
        onTap: playable ? () => onTap(day) : null,
        child: Container(
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: playable ? c.glassFill : null,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: day == today
                  ? c.cyan
                  : playable
                  ? c.glassBorder
                  : Colors.transparent,
            ),
          ),
          child: symbol == null
              ? Center(child: number)
              : Stack(
                  children: [
                    Positioned.fill(
                      top: 8,
                      child: SymbolView(
                        symbol,
                        key: ValueKey('${symbol.name}-${day.key}'),
                        scale: 0.5,
                      ),
                    ),
                    PositionedDirectional(top: 2, start: 4, child: number),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Asks before an earlier day's puzzle, and says that it is only for fun.
Future<bool> _showPastDayDialog(BuildContext context, DailyDay day) async {
  final start = await showDialog<bool>(
    context: context,
    builder: (context) {
      final c = context.colors;
      return AlertDialog(
        key: const ValueKey('past-day-dialog'),
        title: Text(
          '${context.s.daily} · '
          '${MaterialLocalizations.of(context).formatShortMonthDay(day.start)}',
          textAlign: TextAlign.center,
          style: AppTheme.text(size: 18, weight: 300, color: c.textStrong),
        ),
        content: Text(
          context.s.freePlayNote,
          textAlign: TextAlign.center,
          style: AppTheme.text(size: 14, color: c.text),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              context.s.cancel,
              style: AppTheme.text(color: c.textMuted),
            ),
          ),
          TextButton(
            key: const ValueKey('past-day-start'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              context.s.dailyStart,
              style: AppTheme.text(color: c.cyan),
            ),
          ),
        ],
      );
    },
  );
  return start ?? false;
}
