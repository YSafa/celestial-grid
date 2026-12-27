import 'package:binario/core/daily.dart';
import 'package:binario/game/board_cache.dart';
import 'package:binario/game/daily_service.dart';
import 'package:binario/game/level_board.dart';
import 'package:binario/storage/game_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final day = DailyDay.of(DateTime.utc(2026, 12, 27));

  DailyEntry entry(int rank, String name, {bool isMe = false}) => DailyEntry(
    rank: rank,
    name: name,
    isMe: isMe,
    result: DailyResult(
      seconds: 60 + rank,
      moves: 30,
      helpers: rank - 1,
      submittedAt: DateTime.utc(2026, 12, 27, 9),
    ),
  );

  test('a daily leaderboard comes back as it was seen', () {
    final storage = MemoryStorage();
    BoardCache(storage).putDaily(
      DailyLeaderboard(
        day: day,
        players: 120,
        top: [entry(1, 'Nova'), entry(2, 'Orion')],
        me: entry(110, 'Ben', isMe: true),
      ),
    );
    final seen = BoardCache(storage).daily(day)!;
    expect(seen.players, 120);
    expect([for (final e in seen.top) e.name], ['Nova', 'Orion']);
    expect(seen.top[1].result.compareTo(entry(2, 'x').result), 0);
    expect((seen.me!.rank, seen.me!.isMe), (110, true));
    expect(BoardCache(storage).daily(day.previous), isNull);
  });

  test('only the newest two days are kept', () {
    final cache = BoardCache(MemoryStorage());
    DailyLeaderboard board(DailyDay d) =>
        DailyLeaderboard(day: d, players: 0, top: const []);
    final yesterday = day.previous, before = yesterday.previous;
    cache
      ..putDaily(board(before))
      ..putDaily(board(yesterday))
      ..putDaily(board(day));
    expect(cache.daily(day), isNotNull);
    expect(cache.daily(yesterday), isNotNull);
    expect(cache.daily(before), isNull);
  });

  test('the level leaderboard is kept next to the daily ones', () {
    final cache = BoardCache(MemoryStorage())
      ..putDaily(DailyLeaderboard(day: day, players: 0, top: const []))
      ..putLevels(
        const LevelBoard(
          top: [LevelBoardEntry(rank: 1, name: 'Nova', level: 240)],
          me: LevelBoardEntry(rank: 40, name: 'Ben', level: 3, isMe: true),
        ),
      );
    expect(cache.daily(day), isNotNull);
    expect(cache.levels!.top.single.level, 240);
    expect(cache.levels!.me!.isMe, isTrue);
    cache.clear();
    expect(cache.daily(day), isNull);
    expect(cache.levels, isNull);
  });

  test('corrupt data counts as never seen', () {
    final storage = MemoryStorage()
      ..saveBoards({
        'daily': {day.key: 'x'},
        'levels': [1],
      });
    expect(BoardCache(storage).daily(day), isNull);
    expect(BoardCache(storage).levels, isNull);
  });
}
