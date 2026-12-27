import 'package:binario/core/model.dart';
import 'package:binario/game/daily_controller.dart';
import 'package:binario/game/game_controller.dart';
import 'package:binario/game/level_records.dart';
import 'package:binario/game/progress.dart';
import 'package:binario/game/settings.dart';
import 'package:binario/game/wallet.dart';
import 'package:binario/storage/game_storage.dart';
import 'package:binario/ui/app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

void main() {
  final cell = CellPosition(0, 0);

  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    required bool calm,
  }) async {
    tester.view.physicalSize = const Size(1000, 3000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        storageProvider.overrideWithValue(
          MemoryStorage(
            settings: AppSettings(tutorialDone: true, calmMode: calm),
          ),
        ),
        levelGeneratorProvider.overrideWithValue(
          (_) => testLevel(empty: {cell}),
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

  Future<void> winLevel(WidgetTester tester, ProviderContainer c) async {
    await tester.tap(find.byKey(const ValueKey('play-button')));
    await tester.pumpAndSettle();
    while (!c.read(gameControllerProvider)!.isWon) {
      c.read(gameControllerProvider.notifier).tapCell(cell);
    }
    await tester.pumpAndSettle();
  }

  testWidgets('hides time and moves in a level and after the win', (
    tester,
  ) async {
    final container = await pumpApp(tester, calm: true);
    await tester.tap(find.byKey(const ValueKey('play-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('moves')), findsNothing);
    expect(find.text('SÜRE'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('game-back')));
    await tester.pumpAndSettle();

    await winLevel(tester, container);
    expect(find.byKey(const ValueKey('win-panel')), findsOneWidget);
    expect(find.text('SÜRE'), findsNothing);
    expect(find.text('HAMLE'), findsNothing);
    expect(find.byKey(const ValueKey('win-reward')), findsOneWidget);
  });

  testWidgets('counts the level and its dust but sets no records', (
    tester,
  ) async {
    final container = await pumpApp(tester, calm: true);
    final dust = container.read(walletProvider).dust;
    await winLevel(tester, container);
    final progress = container.read(progressProvider);
    expect((progress.currentLevel, progress.solvedCount), (2, 1));
    expect((progress.bestTime, progress.fewestMoves), (null, null));
    expect(Progress.fromJson(progress.toJson()).calmSolved, 1);
    expect(container.read(levelRecordsProvider), isEmpty);
    expect(container.read(walletProvider).dust, greaterThan(dust));
  });

  testWidgets('the statistics name the levels solved in calm mode', (
    tester,
  ) async {
    final container = await pumpApp(tester, calm: true);
    await winLevel(tester, container);
    await tester.tap(find.byKey(const ValueKey('win-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('stats-button')));
    await tester.pumpAndSettle();
    expect(find.text('Sakin mod'), findsOneWidget);
  });

  testWidgets('off, everything is shown and recorded as before', (
    tester,
  ) async {
    final container = await pumpApp(tester, calm: false);
    await winLevel(tester, container);
    expect(find.text('SÜRE'), findsWidgets);
    expect(container.read(levelRecordsProvider), hasLength(1));
    expect(container.read(progressProvider).fewestMoves, isNotNull);
    expect(container.read(progressProvider).calmSolved, 0);
  });

  testWidgets('the settings switch turns it on and it is remembered', (
    tester,
  ) async {
    final container = await pumpApp(tester, calm: false);
    await tester.tap(find.byKey(const ValueKey('home-settings')));
    await tester.pumpAndSettle();
    final calm = find.byKey(const ValueKey('calm-switch'));
    await tester.ensureVisible(calm);
    await tester.pumpAndSettle();
    await tester.tap(calm);
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).calmMode, isTrue);
    final saved = container.read(storageProvider).loadSettings();
    expect(AppSettings.fromJson(saved.toJson()).calmMode, isTrue);
    // Other choices keep it.
    expect(saved.withLanguage('en').calmMode, isTrue);
    expect(saved.withDailyReminder(true).calmMode, isTrue);
  });

  testWidgets('the daily puzzle still shows its time', (tester) async {
    final container = await pumpApp(tester, calm: true);
    await container.read(dailyServiceProvider).setProfileName('Tester');
    await tester.tap(find.byKey(const ValueKey('daily-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('daily-start')));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('moves')), findsOneWidget);
    expect(find.text('SÜRE'), findsOneWidget);
  });
}
