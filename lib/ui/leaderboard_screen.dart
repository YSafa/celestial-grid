import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/daily.dart';
import '../game/board_cache.dart';
import '../game/daily_controller.dart';
import '../game/daily_service.dart';
import '../game/economy.dart';
import '../game/level_board.dart';
import 'daily_ui.dart';
import 'l10n.dart';
import 'share_result.dart';
import 'sound.dart';
import 'theme/app_colors.dart';
import 'theme/app_theme.dart';
import 'widgets/glass.dart';

/// The leaderboards: the daily one ("today" and "yesterday" tabs, with a
/// note that days change at 00:00 UTC, the top [DailyRules.leaderboardTop]
/// and the player's own row under them) and the global "highest level"
/// one ("levels" tab). Each shows what was last seen (see [BoardCache])
/// until the current one arrives.
class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key, this.yesterday = false});

  /// Opens on the "yesterday" tab.
  final bool yesterday;

  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

/// The tabs of [LeaderboardScreen].
enum _Tab { today, yesterday, levels }

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen> {
  late _Tab _tab = widget.yesterday ? _Tab.yesterday : _Tab.today;
  late Future<DailyLeaderboard> _board = _load();
  Future<LevelBoard>? _levels;

  /// What was last seen of the board now loading, if anything.
  DailyLeaderboard? _seenBoard;
  LevelBoard? _seenLevels;

  // A problem can fail a load before the [FutureBuilder] listens: that
  // error is shown there, not reported (hence the `ignore`s).

  Future<DailyLeaderboard> _load() {
    final daily = ref.read(dailyProvider.notifier);
    final cache = ref.read(boardCacheProvider);
    final today = daily.today;
    final day = _tab == _Tab.yesterday ? today.previous : today;
    final seen = cache.daily(day);
    // Solved since it was seen: the old board says "not solved yet".
    final solvedSince =
        seen?.me == null && ref.read(dailyProvider).resultOf(day) != null;
    _seenBoard = solvedSince ? null : seen;
    return daily.leaderboard(day).then((board) {
      cache.putDaily(board);
      return board;
    })..ignore();
  }

  /// The level leaderboard.
  Future<LevelBoard> _loadLevels() {
    final cache = ref.read(boardCacheProvider);
    _seenLevels = cache.levels;
    return ref.read(levelBoardServiceProvider).load().then((board) {
      cache.putLevels(board);
      return board;
    })..ignore();
  }

  void _show(_Tab tab) {
    if (tab == _tab) return;
    setState(() {
      _tab = tab;
      if (tab == _Tab.levels) {
        _levels = _loadLevels();
      } else {
        _board = _load();
      }
    });
  }

  bool _sharing = false;

  /// Shares the player's own [result] of [day], for who left the win screen
  /// without doing so.
  Future<void> _share(DailyDay day, DailyResult result) async {
    if (_sharing) return;
    _sharing = true;
    playSfx(ref, Sfx.click);
    final difficulty = ref.read(dailyProvider).difficultyOf(day);
    await shareDaily(
      context,
      ref,
      DailyShare(
        day: day,
        time: Duration(seconds: result.seconds),
        moves: result.moves,
        helpers: result.helpers,
        streak: ref.read(dailyProvider.notifier).streak.count,
        difficulty: difficulty == null
            ? null
            : difficultyName(context, difficulty),
      ),
    );
    _sharing = false;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final today = ref.read(dailyProvider.notifier).today;
    final mine = ref.watch(dailyProvider).resultOf(today);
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
                      key: const ValueKey('leaderboard-back'),
                      tooltip: context.s.back,
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: Icon(Icons.chevron_left, color: c.textMuted),
                    ),
                    Expanded(
                      child: Text(
                        context.s.upper(context.s.leaderboard),
                        textAlign: TextAlign.center,
                        style: AppTheme.text(
                          size: 18,
                          weight: 300,
                          spacing: 0.15,
                          color: c.textStrong,
                        ),
                      ),
                    ),
                    if (_tab == _Tab.today && mine != null)
                      IconButton(
                        key: const ValueKey('leaderboard-share'),
                        tooltip: context.s.share,
                        onPressed: () => _share(today, mine.result),
                        icon: Icon(Icons.share_outlined, color: c.textMuted),
                      )
                    else
                      const SizedBox(width: 48),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _tab == _Tab.levels
                      ? context.s.levelBoardNote
                      : context.s.leaderboardNote,
                  key: ValueKey(
                    _tab == _Tab.levels
                        ? 'level-board-note'
                        : 'leaderboard-note',
                  ),
                  textAlign: TextAlign.center,
                  style: AppTheme.text(size: 12, color: c.textMuted),
                ),
                const SizedBox(height: 16),
                SegmentedButton<_Tab>(
                  key: const ValueKey('leaderboard-tabs'),
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: _Tab.today,
                      label: Text(context.s.leaderboardToday),
                    ),
                    ButtonSegment(
                      value: _Tab.yesterday,
                      label: Text(context.s.leaderboardYesterday),
                    ),
                    ButtonSegment(
                      value: _Tab.levels,
                      label: Text(
                        context.s.leaderboardLevels,
                        key: const ValueKey('leaderboard-levels-tab'),
                      ),
                    ),
                  ],
                  selected: {_tab},
                  onSelectionChanged: (s) => _show(s.first),
                ),
                const SizedBox(height: 16),
                if (_tab == _Tab.levels)
                  _LevelBoardView(
                    board: _levels!,
                    seen: _seenLevels,
                    onChooseName: () async {
                      // Saving the name also sends the best level
                      // (DailyController.setProfileName).
                      if (await showProfileNameDialog(context, ref) &&
                          mounted) {
                        setState(() {
                          _levels = _loadLevels();
                        });
                      }
                    },
                  )
                else ...[
                  _BoardLoader<DailyLeaderboard>(
                    board: _board,
                    seen: _seenBoard,
                    problem: (context, error) => _Message(
                      error is DailyException
                          ? dailyProblemText(
                              context,
                              error.problem,
                              error.detail,
                            )
                          : context.s.dailyFailed,
                    ),
                    builder: (context, board) => LeaderboardList(board: board),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    context.s.leaderboardPrizes(
                      Economy.dailyPrizes[0],
                      Economy.dailyPrizes[1],
                      Economy.dailyPrizes[2],
                    ),
                    textAlign: TextAlign.center,
                    style: AppTheme.text(size: 12, color: c.amber),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows [seen] (the board as it was last seen) at once with a thin loading
/// bar above it, then [board] in its place. When loading fails, the problem
/// is named above the old board. Without an old board: a spinner, or only
/// the problem.
class _BoardLoader<T extends Object> extends StatelessWidget {
  const _BoardLoader({
    required this.board,
    required this.seen,
    required this.problem,
    required this.builder,
    this.replaces,
  });

  final Future<T> board;
  final T? seen;
  final Widget Function(BuildContext context, Object error) problem;
  final Widget Function(BuildContext context, T board) builder;

  /// Whether the problem is shown instead of the old board, not above it.
  final bool Function(Object error)? replaces;

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    // A new load starts afresh instead of keeping the last tab's rows.
    key: ObjectKey(board),
    future: board,
    builder: (context, snapshot) {
      final error = snapshot.error;
      final data = snapshot.data ?? seen;
      if (error != null && (data == null || (replaces?.call(error) ?? false))) {
        return problem(context, error);
      }
      if (data == null) {
        return const Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      final loading = snapshot.connectionState != ConnectionState.done;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (error != null) problem(context, error),
          SizedBox(
            height: 2,
            child: loading
                ? const LinearProgressIndicator(
                    key: ValueKey('board-refreshing'),
                  )
                : null,
          ),
          const SizedBox(height: 4),
          builder(context, data),
        ],
      );
    },
  );
}

/// The top rows of a [DailyLeaderboard] and, unless the player is among
/// them, the player's own row under a gap. Says so when nobody solved it
/// yet or the player did not.
class LeaderboardList extends StatelessWidget {
  const LeaderboardList({super.key, required this.board});

  final DailyLeaderboard board;

  @override
  Widget build(BuildContext context) {
    final me = board.me;
    final meShown = me != null && board.top.any((e) => e.isMe);
    return GlassCard(
      key: const ValueKey('leaderboard-list'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (board.top.isEmpty)
            _Message(context.s.leaderboardEmpty)
          else
            for (final e in board.top) _Row(entry: e),
          if (me != null && !meShown) ...[const _Gap(), _Row(entry: me)],
          if (me == null && board.top.isNotEmpty) ...[
            const _Gap(),
            _Message(context.s.leaderboardNotPlayed),
          ],
        ],
      ),
    );
  }
}

/// One leaderboard row: place, name, a "no helpers" badge for a solve
/// without hints or undos, time; the player's own row stands out.
class _Row extends StatelessWidget {
  const _Row({required this.entry});

  final DailyEntry entry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final medal = switch (entry.rank) {
      1 => c.amber,
      2 => c.textStrong,
      3 => c.purple,
      _ => c.textMuted,
    };
    final mine = entry.isMe;
    return Container(
      key: ValueKey(mine ? 'leaderboard-me' : 'leaderboard-${entry.rank}'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: mine
          ? BoxDecoration(
              color: c.cyan.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: c.cyanBorder),
            )
          : null,
      child: Row(
        children: [
          SizedBox(
            width: 40,
            child: Text(
              '${entry.rank}.',
              style: AppTheme.monoText(size: 15, color: medal),
            ),
          ),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    entry.name,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.text(
                      size: 15,
                      weight: mine ? 500 : 400,
                      color: mine ? c.textStrong : c.text,
                    ),
                  ),
                ),
                if (entry.result.helpers == 0) ...[
                  const SizedBox(width: 6),
                  _NoHelpersBadge(key: ValueKey('no-helpers-${entry.rank}')),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatDuration(Duration(seconds: entry.result.seconds)),
            style: AppTheme.monoText(size: 15, color: c.cyan),
          ),
        ],
      ),
    );
  }
}

/// The "levels" tab: the best players by highest solved level and the
/// player's own row; without a profile name, a note and a button to
/// choose one (only named players are on the board).
class _LevelBoardView extends StatelessWidget {
  const _LevelBoardView({
    required this.board,
    required this.seen,
    required this.onChooseName,
  });

  final Future<LevelBoard> board;

  /// The board as it was last seen, shown until [board] arrives.
  final LevelBoard? seen;

  /// Asks for a profile name, then reloads the board.
  final VoidCallback onChooseName;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return _BoardLoader<LevelBoard>(
      board: board,
      seen: seen,
      replaces: (error) => error is LevelBoardNeedsName,
      problem: (context, error) {
        if (error is LevelBoardNeedsName) {
          return GlassCard(
            key: const ValueKey('level-board-needs-name'),
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _Message(context.s.levelBoardNeedsName),
                TextButton(
                  key: const ValueKey('level-board-choose-name'),
                  onPressed: onChooseName,
                  child: Text(
                    context.s.profileNameTitle,
                    style: AppTheme.text(color: c.cyan),
                  ),
                ),
              ],
            ),
          );
        }
        return _Message(context.s.dailyFailed);
      },
      builder: (context, data) {
        final me = data.me;
        final meShown = me != null && data.top.any((e) => e.isMe);
        return GlassCard(
          key: const ValueKey('level-board-list'),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (data.top.isEmpty)
                _Message(context.s.leaderboardEmpty)
              else
                for (final e in data.top) _LevelRow(entry: e),
              if (me != null && !meShown) ...[
                const _Gap(),
                _LevelRow(entry: me),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// One level leaderboard row: place, profile name, highest solved level.
class _LevelRow extends StatelessWidget {
  const _LevelRow({required this.entry});

  final LevelBoardEntry entry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final mine = entry.isMe;
    return Container(
      key: ValueKey(mine ? 'level-board-me' : 'level-board-${entry.rank}'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: mine
          ? BoxDecoration(
              color: c.cyan.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: c.cyanBorder),
            )
          : null,
      child: Row(
        children: [
          SizedBox(
            width: 40,
            child: Text(
              '${entry.rank}.',
              style: AppTheme.monoText(size: 15, color: c.textMuted),
            ),
          ),
          Expanded(
            child: Text(
              entry.name,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.text(
                size: 15,
                weight: mine ? 500 : 400,
                color: mine ? c.textStrong : c.text,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${entry.level}',
            style: AppTheme.monoText(size: 15, color: c.amber),
          ),
        ],
      ),
    );
  }
}

/// A small amber chip: solved without a hint or an undo.
class _NoHelpersBadge extends StatelessWidget {
  const _NoHelpersBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: c.amber.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        context.s.noHelpersBadge,
        maxLines: 1,
        style: AppTheme.text(size: 10, weight: 500, color: c.amber),
      ),
    );
  }
}

class _Gap extends StatelessWidget {
  const _Gap();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Center(
      child: Text(
        '⋮',
        style: AppTheme.text(size: 16, color: context.colors.textMuted),
      ),
    ),
  );
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: AppTheme.text(size: 14, color: context.colors.textMuted),
    ),
  );
}

/// The leaderboard of [day] for the daily win screen. Loaded once the
/// player's result is known, and again whenever it changes.
class DailyDayLeaderboard extends ConsumerStatefulWidget {
  const DailyDayLeaderboard({super.key, required this.day});

  final DailyDay day;

  @override
  ConsumerState<DailyDayLeaderboard> createState() =>
      _DailyDayLeaderboardState();
}

class _DailyDayLeaderboardState extends ConsumerState<DailyDayLeaderboard> {
  Future<DailyLeaderboard>? _board;

  @override
  void initState() {
    super.initState();
    if (ref.read(dailyProvider).resultOf(widget.day) != null) _load();
  }

  void _load() => _board = ref
      .read(dailyProvider.notifier)
      .leaderboard(widget.day, top: DailyRules.winBoxTop)
      // Shown as nothing when it fails; the player's row is above anyway.
      .catchError(
        (Object _) => DailyLeaderboard(day: widget.day, top: [], players: 0),
      );

  @override
  Widget build(BuildContext context) {
    ref.listen(
      dailyProvider.select((s) => s.resultOf(widget.day)),
      (_, _) => setState(_load),
    );
    final board = _board;
    if (board == null) return const SizedBox.shrink();
    return FutureBuilder<DailyLeaderboard>(
      future: board,
      builder: (context, snapshot) {
        final data = snapshot.data;
        if (data == null || data.top.isEmpty) return const SizedBox.shrink();
        return LeaderboardList(board: data);
      },
    );
  }
}
