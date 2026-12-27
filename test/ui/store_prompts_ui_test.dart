import 'dart:async';
import 'dart:typed_data';

import 'package:binario/core/daily.dart';
import 'package:binario/core/model.dart';
import 'package:binario/game/board_cache.dart';
import 'package:binario/game/daily_controller.dart';
import 'package:binario/game/daily_service.dart';
import 'package:binario/game/game_controller.dart';
import 'package:binario/game/level_board.dart';
import 'package:binario/game/reminders.dart';
import 'package:binario/game/store_prompts.dart';
import 'package:binario/storage/game_storage.dart';
import 'package:binario/ui/app.dart';
import 'package:binario/ui/share_result.dart';
import 'package:binario/ui/store_prompts_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A daily service whose leaderboard waits for [gate].
class _SlowDaily extends FakeDailyService {
  _SlowDaily({required super.clock});

  Completer<void>? gate;

  @override
  Future<DailyLeaderboard> leaderboard(
    DailyDay day, {
    int top = DailyRules.leaderboardTop,
  }) async {
    await gate?.future;
    return super.leaderboard(day, top: top);
  }
}

void main() {
  late DateTime now;
  late _SlowDaily daily;
  late FakeUpdateService update;
  late FakeReviewService review;
  late List<(String, int?)> shared;
  late bool pictureWorks;

  setUp(() {
    now = DateTime.utc(2026, 12, 27, 9);
    daily = _SlowDaily(clock: () => now);
    update = FakeUpdateService();
    review = FakeReviewService();
    shared = [];
    pictureWorks = true;
  });

  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    PromptState prompts = const PromptState(),
    int solved = 0,
    ReminderService? reminders,
  }) async {
    tester.view.physicalSize = const Size(1000, 3000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        clockProvider.overrideWithValue(() => now),
        storageProvider.overrideWithValue(
          MemoryStorage(
            settings: const AppSettings(tutorialDone: true),
            progress: Progress(currentLevel: solved + 1, solvedCount: solved),
            prompts: prompts,
          ),
        ),
        dailyServiceProvider.overrideWithValue(daily),
        updateServiceProvider.overrideWithValue(update),
        reviewServiceProvider.overrideWithValue(review),
        shareSheetProvider.overrideWithValue(
          (text, {image}) async => shared.add((text, image?.length)),
        ),
        shareImageProvider.overrideWithValue((context, card) async {
          if (!pictureWorks) throw StateError('no picture');
          return Uint8List(7);
        }),
        if (reminders != null)
          reminderServiceProvider.overrideWithValue(reminders),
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

  /// Sends the app to the background and brings it back.
  Future<void> leaveAndReturn(WidgetTester tester) async {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
  }

  /// Opens today's daily and fills it with its solution.
  Future<void> winDaily(WidgetTester tester, ProviderContainer c) async {
    await daily.setProfileName('Tester');
    await tester.tap(find.byKey(const ValueKey('daily-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('daily-start')));
    await tester.pumpAndSettle();
    now = now.add(const Duration(seconds: 72));
    final controller = c.read(dailyGameControllerProvider.notifier);
    final game = c.read(dailyGameControllerProvider)!;
    for (final p in game.board.positions) {
      if (game.board[p] != CellSymbol.empty) continue;
      controller.tapCell(p);
      if (game.generated.solution[p] == CellSymbol.moon) controller.tapCell(p);
    }
    await tester.pump();
    await tester.pump();
  }

  group('update', () {
    testWidgets('is offered on the menu and installed after leaving it', (
      tester,
    ) async {
      update.status = UpdateStatus.available;
      await pumpApp(tester);
      expect(update.downloads, 1);
      expect(update.installs, 0);
      await leaveAndReturn(tester);
      expect(update.installs, 1);
    });

    testWidgets('is not installed when another screen is in front', (
      tester,
    ) async {
      // An ad or a purchase window also sends the app to the background.
      update.status = UpdateStatus.downloaded;
      await pumpApp(tester);
      await tester.tap(find.byKey(const ValueKey('shop-button')));
      await tester.pumpAndSettle();
      await leaveAndReturn(tester);
      expect(update.installs, 0);
    });

    testWidgets('a "no" is not asked again for three days', (tester) async {
      update
        ..status = UpdateStatus.available
        ..accepts = false;
      await pumpApp(tester);
      expect(update.downloads, 1);
      await leaveAndReturn(tester);
      expect((update.downloads, update.installs), (1, 0));
      now = now.add(const Duration(days: 3));
      await leaveAndReturn(tester);
      expect(update.downloads, 2);
    });

    testWidgets('is never offered over a level', (tester) async {
      await pumpApp(tester);
      await tester.tap(find.byKey(const ValueKey('levels-button')));
      await tester.pumpAndSettle();
      update.status = UpdateStatus.available;
      await leaveAndReturn(tester);
      expect(update.downloads, 0);
    });
  });

  group('review', () {
    final longAgo = PromptState(firstSeen: DateTime(2026, 12, 1));

    testWidgets('is asked once after a daily win', (tester) async {
      final container = await pumpApp(tester, prompts: longAgo, solved: 20);
      await winDaily(tester, container);
      expect(review.requests, 0, reason: 'the win comes first');
      await tester.pump(reviewDelay);
      await tester.pump();
      expect(review.requests, 1);
      expect(container.read(promptsProvider.notifier).reviewDue, isFalse);
    });

    testWidgets('does not follow the reminder question', (tester) async {
      final container = await pumpApp(
        tester,
        prompts: longAgo,
        solved: 20,
        reminders: FakeReminderService(),
      );
      await winDaily(tester, container);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('reminder-no')));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      expect(review.requests, 0);
      expect(container.read(promptsProvider.notifier).reviewDue, isTrue);
    });

    testWidgets('is dropped when the player already left the win', (
      tester,
    ) async {
      final container = await pumpApp(tester, prompts: longAgo, solved: 20);
      await winDaily(tester, container);
      await tester.tap(find.byKey(const ValueKey('win-menu')));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      expect(review.requests, 0);
    });
  });

  testWidgets('the daily result is shared as a picture with the link', (
    tester,
  ) async {
    final container = await pumpApp(tester);
    await winDaily(tester, container);
    await tester.tap(find.byKey(const ValueKey('share-result')));
    await tester.pumpAndSettle();
    expect(shared, [
      (
        'Celestial Grid · Günlük bulmaca · 27 Ara\n'
            'https://play.google.com/store/apps/details?id=com.ysafa.binario',
        7,
      ),
    ]);
  });

  testWidgets('the leaderboard shares today\'s own result too', (tester) async {
    final container = await pumpApp(tester);
    Finder share() => find.byKey(const ValueKey('leaderboard-share'));
    await tester.tap(find.byKey(const ValueKey('home-leaderboard')));
    await tester.pumpAndSettle();
    expect(share(), findsNothing, reason: 'nothing solved yet');
    await tester.tap(find.byKey(const ValueKey('leaderboard-back')));
    await tester.pumpAndSettle();
    await winDaily(tester, container);
    await tester.tap(find.byKey(const ValueKey('next-level')));
    await tester.pumpAndSettle();
    await tester.tap(share());
    await tester.pumpAndSettle();
    expect(shared, hasLength(1));
    await tester.tap(find.text('Dün'));
    await tester.pumpAndSettle();
    expect(share(), findsNothing);
  });

  testWidgets('without a picture the result is shared in words', (
    tester,
  ) async {
    pictureWorks = false;
    final container = await pumpApp(tester);
    await winDaily(tester, container);
    await tester.tap(find.byKey(const ValueKey('share-result')));
    await tester.pumpAndSettle();
    final moves = container.read(dailyGameControllerProvider)!.moves;
    expect(shared, [
      (
        'Celestial Grid · Günlük bulmaca · 27 Ara\n'
            '⏱ 01:12 · Hamle: $moves · ⭐ Yardımcısız\n'
            'https://play.google.com/store/apps/details?id=com.ysafa.binario',
        null,
      ),
    ]);
  });

  group('leaderboards', () {
    testWidgets('show what was last seen until the new one arrives', (
      tester,
    ) async {
      final container = await pumpApp(tester);
      Finder trophy() => find.byKey(const ValueKey('home-leaderboard'));
      await tester.tap(trophy());
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('leaderboard-1')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('leaderboard-back')));
      await tester.pumpAndSettle();

      final gate = daily.gate = Completer<void>();
      await tester.tap(trophy());
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(const ValueKey('leaderboard-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('board-refreshing')), findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('leaderboard-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('board-refreshing')), findsNothing);
      expect(
        container.read(boardCacheProvider).daily(DailyDay.of(now)),
        isNotNull,
      );
    });

    testWidgets('stay on screen, with the problem named, when offline', (
      tester,
    ) async {
      final container = await pumpApp(tester);
      container
          .read(boardCacheProvider)
          .putDaily(await daily.leaderboard(DailyDay.of(now)));
      daily.offline = true;
      await tester.tap(find.byKey(const ValueKey('home-leaderboard')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('leaderboard-1')), findsOneWidget);
      expect(find.textContaining('internet'), findsOneWidget);
    });

    testWidgets('a new profile name forgets the remembered ones', (
      tester,
    ) async {
      final container = await pumpApp(tester);
      final cache = container.read(boardCacheProvider)
        ..putLevels(const LevelBoard(top: []));
      await container.read(dailyProvider.notifier).setProfileName('Yeni');
      expect(cache.levels, isNull);
    });
  });
}
