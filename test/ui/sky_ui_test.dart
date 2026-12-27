import 'package:binario/core/constellations.dart';
import 'package:binario/core/model.dart';
import 'package:binario/ads/ad_service.dart';
import 'package:binario/game/ads.dart';
import 'package:binario/game/game_controller.dart';
import 'package:binario/storage/game_storage.dart';
import 'package:binario/ui/app.dart';
import 'package:binario/ui/loading_screen.dart';
import 'package:binario/ui/widgets/constellation_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

void main() {
  final cell = CellPosition(0, 0);
  late FakeAdService ads;
  setUp(() => ads = FakeAdService());

  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    int level = 1,
    AdState adState = const AdState(),
    bool still = false,
  }) async {
    tester.view.physicalSize = const Size(1000, 3000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    if (still) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
    }
    final container = ProviderContainer(
      overrides: [
        storageProvider.overrideWithValue(
          MemoryStorage(
            settings: const AppSettings(
              tutorialDone: true,
              challengeSeen: true,
            ),
            progress: Progress(currentLevel: level, solvedCount: level - 1),
            ads: adState,
          ),
        ),
        adServiceProvider.overrideWithValue(ads),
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

  /// Plays the menu's level to its win and taps "next".
  Future<void> winAndGoOn(WidgetTester tester, ProviderContainer c) async {
    await tester.tap(find.byKey(const ValueKey('play-button')));
    await tester.pumpAndSettle();
    while (!c.read(gameControllerProvider)!.isWon) {
      c.read(gameControllerProvider.notifier).tapCell(cell);
    }
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('next-level')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Finder loading() => find.byKey(const ValueKey('loading-screen'));
  Finder name() => find.byKey(const ValueKey('constellation-name'));

  testWidgets('a first solve sends its star to the constellation', (
    tester,
  ) async {
    final container = await pumpApp(tester, level: 3);
    await winAndGoOn(tester, container);
    expect(loading(), findsOneWidget);
    expect(
      find.descendant(of: loading(), matching: find.byType(ConstellationView)),
      findsOneWidget,
    );
    expect(name(), findsNothing);
    // After the flight the next level is there.
    await tester.pump(LoadingScreen.flight);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(loading(), findsNothing);
    expect(container.read(gameControllerProvider)!.level, 4);
  });

  testWidgets('a tap skips the flight', (tester) async {
    final container = await pumpApp(tester, level: 3);
    await winAndGoOn(tester, container);
    await tester.tap(loading());
    await tester.pump();
    await tester.pump();
    expect(container.read(gameControllerProvider)!.level, 4);
    await tester.pumpAndSettle();
  });

  testWidgets('the tenth star completes it, with name and reward', (
    tester,
  ) async {
    final container = await pumpApp(tester, level: 10);
    await winAndGoOn(tester, container);
    await tester.pump(LoadingScreen.flight);
    expect(name(), findsOneWidget);
    expect(find.text('Takımyıldız tamamlandı!'), findsOneWidget);
    expect(find.text('+1 ipucu hakkı, +2 geri al hakkı'), findsOneWidget);
    expect(find.byKey(const ValueKey('story-line')), findsNothing);
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(container.read(gameControllerProvider)!.level, 11);
  });

  testWidgets('every fifth constellation tells a line of the story', (
    tester,
  ) async {
    final container = await pumpApp(tester, level: 50);
    await winAndGoOn(tester, container);
    await tester.pump(LoadingScreen.flight);
    expect(find.text('Denizciler yeniden yolunu buldu.'), findsOneWidget);
    await tester.tap(loading());
    await tester.pumpAndSettle();
  });

  testWidgets('a replayed level lights nothing', (tester) async {
    final container = await pumpApp(tester, level: 5);
    container.read(gameControllerProvider.notifier).startLevel(2);
    await tester.pumpAndSettle();
    await winAndGoOn(tester, container);
    expect(loading(), findsOneWidget);
    expect(
      find.descendant(of: loading(), matching: find.byType(ConstellationView)),
      findsNothing,
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  });

  testWidgets('phones without animations see the star in place', (
    tester,
  ) async {
    final container = await pumpApp(tester, level: 3, still: true);
    await winAndGoOn(tester, container);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(container.read(gameControllerProvider)!.level, 4);
  });

  testWidgets('no ad when a constellation is completed; it comes next', (
    tester,
  ) async {
    final container = await pumpApp(
      tester,
      level: 20,
      adState: const AdState(solvesSinceInterstitial: 2),
    );
    await winAndGoOn(tester, container);
    expect((ads.interstitialsPrepared, ads.interstitialsShown), (0, 0));
    expect(container.read(adsProvider.notifier).interstitialDue(21), isTrue);
    await tester.tap(loading());
    await tester.pumpAndSettle();
    container.read(gameControllerProvider.notifier).tapCell(cell);
    while (!container.read(gameControllerProvider)!.isWon) {
      container.read(gameControllerProvider.notifier).tapCell(cell);
    }
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('next-level')));
    await tester.pump();
    expect(ads.interstitialsShown, 1);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  });

  testWidgets('the menu opens the sky at the current chapter', (tester) async {
    await pumpApp(tester, level: 178);
    final current = constellations[17].name;
    expect(find.text('$current · 7/10'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('sky-button')));
    await tester.pumpAndSettle();
    expect(find.text('17/40'), findsOneWidget);
    // Three chapters are told, the fourth is under way.
    expect(find.byKey(const ValueKey('story-2')), findsOneWidget);
    expect(find.byKey(const ValueKey('story-3')), findsNothing);
    final tile = find.byKey(const ValueKey('constellation-17'));
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('constellation-dialog')), findsOneWidget);
    expect(find.text('Bölüm 171–180'), findsOneWidget);
  });

  testWidgets('the second round shines in gold and keeps the sky lit', (
    tester,
  ) async {
    await pumpApp(tester, level: 413);
    await tester.tap(find.byKey(const ValueKey('sky-button')));
    await tester.pumpAndSettle();
    ConstellationView view(int i) => tester.widget(
      find.descendant(
        of: find.byKey(ValueKey('constellation-$i')),
        matching: find.byType(ConstellationView),
      ),
    );
    expect((view(0).lit, view(0).golden), (10, true));
    expect((view(1).lit, view(1).golden), (2, false));
    expect((view(30).lit, view(30).golden), (10, false));
    expect(find.byKey(const ValueKey('story-7')), findsOneWidget);
  });
}
