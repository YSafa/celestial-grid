import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/daily.dart';
import '../storage/game_storage.dart';

export '../storage/game_storage.dart' show Progress;

/// The player's progress and statistics, loaded from and saved to storage.
final progressProvider = NotifierProvider<ProgressController, Progress>(
  ProgressController.new,
);

/// Keeps [Progress] up to date and persisted.
class ProgressController extends Notifier<Progress> {
  @override
  Progress build() => ref.read(storageProvider).loadProgress();

  /// Records that [level] was solved in [time] with [moves] moves using
  /// [hints] hints, and unlocks the following level. In [calm] mode the
  /// solve counts, but sets no best time or fewest moves.
  void levelCompleted(
    int level, {
    Duration time = Duration.zero,
    int hints = 0,
    int? moves,
    bool calm = false,
  }) {
    final p = state;
    final best = p.bestTime;
    final fastest = !calm && (best == null || time < best);
    final record =
        !calm &&
        moves != null &&
        (p.fewestMoves == null || moves < p.fewestMoves!);
    state = Progress(
      currentLevel: level >= p.currentLevel ? level + 1 : p.currentLevel,
      solvedCount: p.solvedCount + 1,
      totalTime: p.totalTime + time,
      bestTime: fastest ? time : best,
      bestTimeLevel: fastest ? level : p.bestTimeLevel,
      hintsUsed: p.hintsUsed + hints,
      solvedWithoutHints: p.solvedWithoutHints + (hints == 0 ? 1 : 0),
      fewestMoves: record ? moves : p.fewestMoves,
      fewestMovesLevel: record ? level : p.fewestMovesLevel,
      totalMoves: p.totalMoves + (moves ?? 0),
      movesRecorded: p.movesRecorded + (moves == null ? 0 : 1),
      calmSolved: p.calmSolved + (calm ? 1 : 0),
      solvedDays: p.solvedDays,
      lateDays: p.lateDays,
    );
    ref.read(storageProvider).saveProgress(state);
  }

  /// Marks the daily puzzle of [day] on the calendar as solved on its day,
  /// or [late]: from the calendar afterwards.
  void dailySolved(DailyDay day, {bool late = false}) => late
      ? _saveDays(lateDays: {...state.lateDays, day.key})
      : _saveDays(solvedDays: {...state.solvedDays, day.key});

  /// Adds [days] that the server knows were solved on their day.
  void mergeSolvedDays(Set<DailyDay> days) =>
      _saveDays(solvedDays: {...state.solvedDays, for (final d in days) d.key});

  /// Saves the calendar if it gained a day (days are never taken away).
  void _saveDays({Set<String>? solvedDays, Set<String>? lateDays}) {
    final solved = solvedDays ?? state.solvedDays;
    final late = lateDays ?? state.lateDays;
    if (solved.length == state.solvedDays.length &&
        late.length == state.lateDays.length) {
      return;
    }
    state = Progress.fromJson({
      ...state.toJson(),
      'solvedDays': solved.toList(),
      'lateDays': late.toList(),
    });
    ref.read(storageProvider).saveProgress(state);
  }

  /// Unlocks the level after [level] as if all levels up to it were solved
  /// (a redeem code that gives lost progress back). Returns whether that was
  /// further than the player already is; otherwise nothing changes. The
  /// statistics stay as they are: these solves were not made here.
  bool restoreUpTo(int level) {
    if (level < state.currentLevel) return false;
    state = Progress.fromJson({...state.toJson(), 'currentLevel': level + 1});
    ref.read(storageProvider).saveProgress(state);
    return true;
  }
}
