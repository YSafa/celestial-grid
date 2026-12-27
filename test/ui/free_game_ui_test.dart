import 'package:binario/core/daily.dart';
import 'package:binario/core/duel.dart';
import 'package:binario/core/model.dart';
import 'package:binario/game/daily_controller.dart';
import 'package:binario/game/daily_service.dart';
import 'package:binario/game/free_game.dart';
import 'package:binario/game/game_controller.dart';
import 'package:binario/game/level_board.dart';
import 'package:binario/game/level_records.dart';
import 'package:binario/game/progress.dart';
import 'package:binario/game/wallet.dart';
import 'package:binario/storage/game_storage.dart';
import 'package:binario/ui/app.dart';
import 'package:binario/ui/duel_ui.dart';
import 'package:binario/ui/share_result.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

void main() {
  late DateTime now;
  late FakeDailyService daily;
  late FakeLevelBoardService board;
  late List<String> shared;
  final cell = CellPosition(0, 0);
  const duel = Duel(level: 84, time: Duration(seconds: 72), moves: 40);

  TestWidgetsFlutterBinding.ensureInitialized();
  IncomingDuel.listen();

  setUp(() {
    now = DateTime.utc(2027, 1, 3, 9);
    daily = FakeDailyService(clock: () => now, name: 'Tester');
    board = FakeLevelBoardService();
    shared = [];
  });

  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    Progress progress = const Progress(),
    AppSettings settings = const AppSettings(tutorialDone: true),
  }) async {
    tester.view.physicalSize = const Size(1000, 3000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        clockProvider.overrideWithValue(() => now),
        storageProvider.overrideWithValue(
          MemoryStorage(settings: settings, progress: progress),
        ),
        dailyServiceProvider.overrideWithValue(daily),
        levelBoardServiceProvider.overrideWithValue(board),
        levelGeneratorProvider.overrideWithValue(
          (_) => testLevel(empty: {cell}),
        ),
        shareImageProvider.overrideWithValue((_, _) async => Uint8List(1)),
        shareSheetProvider.overrideWithValue(
          (text, {image}) async => shared.add(text),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const BinarioApp(),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  /// Opens [duel]'s link as Android does while the app runs.
  Future<void> openLink(WidgetTester tester) async {
    await tester.binding.handlePushRoute('${duel.link}');
    await tester.pumpAndSettle();
  }

  void solveFree(ProviderContainer container) {
    final controller = container.read(freeGameProvider.notifier);
    final game = container.read(freeGameProvider)!;
    for (final p in game.board.positions) {
      while (container.read(freeGameProvider)!.board[p] !=
          game.generated.solution[p]) {
        controller.tapCell(p);
      }
    }
  }

  group('duel', () {
    testWidgets('a link offers the duel; the level need not be reached', (
      tester,
    ) async {
      final container = await pumpApp(tester);
      await openLink(tester);
      expect(find.byKey(const ValueKey('duel-invite')), findsOneWidget);
      expect(find.textContaining('84. bölümü 01:12'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('duel-yes')));
      await tester.pumpAndSettle();
      expect(find.text('DÜELLO'), findsOneWidget);
      expect(container.read(freeGameProvider)!.level, 84);
      expect(find.byKey(const ValueKey('rewind-button')), findsNothing);
    });

    testWidgets('a faster solve wins, counts for nothing and can be sent', (
      tester,
    ) async {
      final container = await pumpApp(tester);
      final dust = container.read(walletProvider).dust;
      final sent = board.submitted.length;
      await openLink(tester);
      await tester.tap(find.byKey(const ValueKey('duel-yes')));
      await tester.pumpAndSettle();
      now = now.add(const Duration(seconds: 65));
      solveFree(container);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('duel-won')), findsOneWidget);
      expect(find.byKey(const ValueKey('win-reward')), findsNothing);
      expect(container.read(walletProvider).dust, dust);
      expect(container.read(progressProvider).currentLevel, 1);
      expect(container.read(progressProvider).solvedCount, 0);
      expect(container.read(levelRecordsProvider), isEmpty);
      expect(board.submitted, hasLength(sent));

      await tester.tap(find.byKey(const ValueKey('next-level')));
      await tester.pumpAndSettle();
      expect(shared.single, contains('?l=84&t=65&m=1'));
    });

    testWidgets('a slower solve loses', (tester) async {
      final container = await pumpApp(tester);
      await openLink(tester);
      await tester.tap(find.byKey(const ValueKey('duel-yes')));
      await tester.pumpAndSettle();
      now = now.add(const Duration(seconds: 80));
      solveFree(container);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('duel-lost')), findsOneWidget);
    });

    testWidgets('an open level is kept', (tester) async {
      final container = await pumpApp(tester);
      await tester.tap(find.byKey(const ValueKey('play-button')));
      await tester.pumpAndSettle();
      await openLink(tester);
      await tester.tap(find.byKey(const ValueKey('duel-yes')));
      await tester.pumpAndSettle();
      final level = container.read(gameControllerProvider)!;
      expect((level.level, level.runningSince), (1, null));
      await tester.tap(find.byKey(const ValueKey('game-back')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('play-button')), findsOneWidget);
    });

    testWidgets('a won level is sent with its number and time', (tester) async {
      final container = await pumpApp(tester);
      await tester.tap(find.byKey(const ValueKey('play-button')));
      await tester.pumpAndSettle();
      now = now.add(const Duration(seconds: 20));
      final controller = container.read(gameControllerProvider.notifier);
      while (!container.read(gameControllerProvider)!.isWon) {
        controller.tapCell(cell);
      }
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('send-duel')));
      await tester.pumpAndSettle();
      expect(shared.single, contains('1. bölümü 00:20 sürede çözdüm'));
      expect(shared.single, contains('?l=1&t=20&m=1'));
    });

    testWidgets('calm mode has no time to send', (tester) async {
      final container = await pumpApp(
        tester,
        settings: const AppSettings(tutorialDone: true, calmMode: true),
      );
      await tester.tap(find.byKey(const ValueKey('play-button')));
      await tester.pumpAndSettle();
      final controller = container.read(gameControllerProvider.notifier);
      while (!container.read(gameControllerProvider)!.isWon) {
        controller.tapCell(cell);
      }
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('win-menu')), findsOneWidget);
      expect(find.byKey(const ValueKey('send-duel')), findsNothing);
    });
  });

  group('calendar', () {
    Future<void> openCalendar(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('calendar-button')));
      await tester.pumpAndSettle();
    }

    Finder day(String key) => find.byKey(ValueKey('day-$key'));

    testWidgets('plays a missed day for fun and marks it with a moon', (
      tester,
    ) async {
      final container = await pumpApp(tester);
      final dust = container.read(walletProvider).dust;
      await openCalendar(tester);
      expect(find.text('0 / 31'), findsOneWidget);
      await tester.tap(day('2027-01-02'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('past-day-start')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('moves')), findsOneWidget);
      solveFree(container);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('win-panel')), findsOneWidget);
      expect(container.read(walletProvider).dust, dust);
      expect(container.read(dailyProvider.notifier).streak.count, 0);

      await tester.tap(find.byKey(const ValueKey('next-level')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('moon-2027-01-02')), findsOneWidget);
      expect(find.text('1 / 31'), findsOneWidget);
    });

    testWidgets('days the server knows get a star', (tester) async {
      final earlier = DailyDay(2027, 1, 1);
      now = DateTime.utc(2027, 1, 1, 9);
      await daily.start(earlier);
      now = now.add(const Duration(minutes: 2));
      await daily.submit(
        earlier,
        board: solvedDaily(await daily.puzzle(earlier)).solution,
        seconds: 60,
        moves: 30,
        helpers: 0,
      );
      now = DateTime.utc(2027, 1, 3, 9);
      await pumpApp(tester);
      await openCalendar(tester);
      expect(find.byKey(const ValueKey('star-2027-01-01')), findsOneWidget);
    });

    testWidgets('goes back to the first month and no further', (tester) async {
      await pumpApp(tester);
      await openCalendar(tester);
      IconButton button(String name) =>
          tester.widget(find.byKey(ValueKey('calendar-$name')));
      expect(button('next').onPressed, isNull);
      await tester.tap(find.byKey(const ValueKey('calendar-previous')));
      await tester.pumpAndSettle();
      expect(find.text('0 / 26'), findsOneWidget);
      expect(button('previous').onPressed, isNull);
      // No puzzle existed on the 5th, and none exists yet for tomorrow.
      expect(tester.widget<InkWell>(day('2026-12-05')).onTap, isNull);
      expect(tester.widget<InkWell>(day('2026-12-06')).onTap, isNotNull);
      await tester.tap(find.byKey(const ValueKey('calendar-next')));
      await tester.pumpAndSettle();
      expect(tester.widget<InkWell>(day('2027-01-04')).onTap, isNull);
    });

    testWidgets('a full month gets its medal', (tester) async {
      await pumpApp(
        tester,
        progress: Progress(
          solvedDays: {for (var d = 6; d <= 20; d++) DailyDay(2026, 12, d).key},
          lateDays: {for (var d = 21; d <= 31; d++) DailyDay(2026, 12, d).key},
        ),
      );
      await openCalendar(tester);
      expect(find.byKey(const ValueKey('calendar-medal')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('calendar-previous')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('calendar-medal')), findsOneWidget);
      expect(find.text('26 / 26'), findsOneWidget);
    });

    testWidgets('offline, an earlier day explains the problem', (tester) async {
      await pumpApp(tester);
      daily.offline = true;
      await openCalendar(tester);
      await tester.tap(day('2027-01-01'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('past-day-start')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('daily-problem-offline')),
        findsOneWidget,
      );
    });
  });

  test('solved days are kept by a level win and by saving', () {
    final storage = MemoryStorage();
    final container = ProviderContainer(
      overrides: [storageProvider.overrideWithValue(storage)],
    );
    addTearDown(container.dispose);
    container.read(progressProvider.notifier)
      ..dailySolved(DailyDay(2027, 1, 1))
      ..dailySolved(DailyDay(2027, 1, 2), late: true)
      ..levelCompleted(1, time: const Duration(seconds: 9), moves: 5);
    final back = Progress.fromJson(storage.loadProgress().toJson());
    expect(back.solvedDays, {'2027-01-01'});
    expect(back.lateDays, {'2027-01-02'});
    expect(back.currentLevel, 2);
  });
}
