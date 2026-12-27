import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/daily.dart';
import '../core/daily_puzzles.dart';
import '../core/duel.dart';
import '../core/generator.dart';
import '../core/model.dart';
import 'daily_controller.dart';
import 'game_controller.dart';
import 'game_state.dart';
import 'progress.dart';

/// The puzzle played just for fun: a friend's [Duel] or a daily puzzle of an
/// earlier day; `null` when there is none.
final freeGameProvider = NotifierProvider<FreeGameController, GameState?>(
  FreeGameController.new,
);

/// Plays a puzzle that counts for nothing on top of [GameController]: no
/// star dust, records, level progress, streak, leaderboard or ads. Helpers
/// are the free ones of a daily puzzle. It is not saved: an unfinished one
/// can be continued only while the app runs.
///
/// Solving an earlier day marks it on the calendar.
class FreeGameController extends GameController with DailyHelpers {
  /// The duel being played, or `null` for a daily puzzle.
  Duel? get duel => _duel;
  Duel? _duel;

  /// The difficulty of the daily puzzle being played.
  DailyDifficulty? get difficulty => _difficulty;
  DailyDifficulty? _difficulty;

  @override
  GameState? build() => null;

  /// Starts [duel] on its level's puzzle [generated], with the clock running.
  void beginDuel(Duel duel, GeneratedPuzzle generated) {
    _duel = duel;
    _difficulty = null;
    _begin(generated, level: duel.level);
  }

  /// Starts the puzzle of an earlier day, or goes on with it when it was
  /// left unfinished.
  void beginDaily(DailyPuzzle daily) {
    final current = state;
    if (current != null && current.day == daily.day && !current.isWon) {
      resume();
      return;
    }
    _duel = null;
    _difficulty = daily.difficulty;
    _begin(solvedDaily(daily), day: daily.day);
  }

  void _begin(GeneratedPuzzle generated, {int level = 0, DailyDay? day}) =>
      publish(
        GameState(
          level: level,
          isChallenge: false,
          generated: generated,
          board: generated.puzzle.initialBoard(),
          runningSince: now(),
          day: day,
        ),
      );

  @override
  void startLevel(int level, {GeneratedPuzzle? generated}) =>
      throw UnsupportedError('Free games start with beginDuel or beginDaily');

  @override
  GameState onWin(GameState won, CellPosition? tappedCell) {
    final day = won.day;
    if (day != null) {
      ref.read(progressProvider.notifier).dailySolved(day, late: true);
    }
    return won.copyWith(
      elapsedBefore: won.elapsedAt(now()),
      runningSince: null,
      lastMove: tappedCell,
    );
  }

  @override
  void save(GameState game) {}
}
