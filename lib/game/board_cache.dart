import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/daily.dart';
import '../storage/game_storage.dart';
import 'daily_service.dart';
import 'level_board.dart';

/// The leaderboards as they were last seen.
final boardCacheProvider = Provider<BoardCache>(
  (ref) => BoardCache(ref.watch(storageProvider)),
);

/// Remembers the last seen leaderboards on the phone, so the leaderboard
/// screen can show them at once while the current ones are on their way:
/// the first request after the app starts also has to connect, sign in and
/// pass App Check, which can take seconds.
///
/// Must be [clear]ed when the player's profile changes (the rows remember
/// which one is the player's).
class BoardCache {
  BoardCache(this._storage);

  final GameStorage _storage;

  /// How many days are kept (today's and yesterday's tab).
  static const days = 2;

  /// The leaderboard of [day] as last seen, or `null`.
  DailyLeaderboard? daily(DailyDay day) =>
      _read(() => _dailyFrom(day, _map(_dailies()[day.key])));

  /// Remembers [board], dropping the oldest days.
  void putDaily(DailyLeaderboard board) {
    final all = {..._dailies(), board.day.key: _dailyJson(board)};
    final kept = (all.keys.toList()..sort()).reversed.take(days).toSet();
    _save({
      'daily': {
        for (final e in all.entries)
          if (kept.contains(e.key)) e.key: e.value,
      },
    });
  }

  /// The level leaderboard as last seen, or `null`.
  LevelBoard? get levels =>
      _read(() => _levelsFrom(_map(_storage.loadBoards()['levels'])));

  /// Remembers the level leaderboard [board].
  void putLevels(LevelBoard board) => _save({
    'levels': {
      'top': [for (final e in board.top) _levelJson(e)],
      if (board.me != null) 'me': _levelJson(board.me!),
    },
  });

  /// Forgets everything (the player's profile changed).
  void clear() => _storage.saveBoards(const {});

  void _save(Map<String, Object?> part) =>
      _storage.saveBoards({..._storage.loadBoards(), ...part});

  Map<String, Object?> _dailies() {
    final value = _storage.loadBoards()['daily'];
    return value is Map ? value.cast<String, Object?>() : const {};
  }

  /// Runs [read]; missing or corrupt data counts as never seen.
  static T? _read<T>(T Function() read) {
    try {
      return read();
    } on Object {
      return null;
    }
  }

  static Map<String, Object?> _map(Object? value) =>
      (value! as Map).cast<String, Object?>();

  static Map<String, Object?> _dailyJson(DailyLeaderboard board) => {
    'players': board.players,
    'top': [for (final e in board.top) _entryJson(e)],
    if (board.me != null) 'me': _entryJson(board.me!),
  };

  static DailyLeaderboard _dailyFrom(DailyDay day, Map<String, Object?> json) =>
      DailyLeaderboard(
        day: day,
        players: json['players']! as int,
        top: [
          for (final e in json['top']! as List<Object?>) _entryFrom(_map(e)),
        ],
        me: json['me'] == null ? null : _entryFrom(_map(json['me'])),
      );

  static Map<String, Object?> _entryJson(DailyEntry entry) => {
    'rank': entry.rank,
    'name': entry.name,
    'seconds': entry.result.seconds,
    'moves': entry.result.moves,
    'helpers': entry.result.helpers,
    'at': entry.result.submittedAt.millisecondsSinceEpoch,
    if (entry.isMe) 'isMe': true,
  };

  static DailyEntry _entryFrom(Map<String, Object?> json) => DailyEntry(
    rank: json['rank']! as int,
    name: json['name']! as String,
    result: DailyResult(
      seconds: json['seconds']! as int,
      moves: json['moves']! as int,
      helpers: json['helpers']! as int,
      submittedAt: DateTime.fromMillisecondsSinceEpoch(
        json['at']! as int,
        isUtc: true,
      ),
    ),
    isMe: json['isMe'] == true,
  );

  static LevelBoard _levelsFrom(Map<String, Object?> json) => LevelBoard(
    top: [for (final e in json['top']! as List<Object?>) _levelFrom(_map(e))],
    me: json['me'] == null ? null : _levelFrom(_map(json['me'])),
  );

  static Map<String, Object?> _levelJson(LevelBoardEntry entry) => {
    'rank': entry.rank,
    'name': entry.name,
    'level': entry.level,
    if (entry.isMe) 'isMe': true,
  };

  static LevelBoardEntry _levelFrom(Map<String, Object?> json) =>
      LevelBoardEntry(
        rank: json['rank']! as int,
        name: json['name']! as String,
        level: json['level']! as int,
        isMe: json['isMe'] == true,
      );
}
