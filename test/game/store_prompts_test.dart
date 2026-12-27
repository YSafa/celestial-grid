import 'package:binario/game/game_controller.dart';
import 'package:binario/game/store_prompts.dart';
import 'package:binario/storage/game_storage.dart';
import 'package:binario/version.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DateTime now;

  PromptsController prompts(MemoryStorage storage) {
    final container = ProviderContainer(
      overrides: [
        clockProvider.overrideWithValue(() => now),
        storageProvider.overrideWithValue(storage),
      ],
    );
    addTearDown(container.dispose);
    return container.read(promptsProvider.notifier);
  }

  setUp(() => now = DateTime(2026, 12, 27, 12));

  test('the update window comes back after three days', () {
    final storage = MemoryStorage();
    final controller = prompts(storage);
    expect(controller.updateDue, isTrue);
    controller.updateAsked();
    expect(controller.updateDue, isFalse);
    now = now.add(const Duration(days: 2, hours: 23));
    expect(controller.updateDue, isFalse);
    now = now.add(const Duration(hours: 1));
    expect(controller.updateDue, isTrue);
  });

  test('a review needs 15 solves, 3 days and a new app version', () {
    final storage = MemoryStorage(
      progress: const Progress(currentLevel: 16, solvedCount: 15),
    );
    final controller = prompts(storage);
    expect(controller.reviewDue, isFalse, reason: 'first day');
    now = now.add(const Duration(days: 3));
    expect(controller.reviewDue, isTrue);
    controller.reviewAsked();
    expect(controller.reviewDue, isFalse);
    expect(storage.loadPrompts().reviewVersion, appVersion);
    // The next version may ask again; the first day is remembered.
    storage.savePrompts(storage.loadPrompts().copyWith(reviewVersion: '1.0.0'));
    expect(prompts(storage).reviewDue, isTrue);
  });

  test('a new player is not asked for a review', () {
    final controller = prompts(
      MemoryStorage(
        progress: const Progress(currentLevel: 15, solvedCount: 14),
      ),
    );
    now = now.add(const Duration(days: 30));
    expect(controller.reviewDue, isFalse);
  });

  test('the state survives saving', () {
    final state = PromptState(
      firstSeen: now,
      updateAskedAt: now.add(const Duration(days: 1)),
      reviewVersion: '2.1.2',
    );
    final back = PromptState.fromJson(state.toJson());
    expect(back.firstSeen, state.firstSeen);
    expect(back.updateAskedAt, state.updateAskedAt);
    expect(back.reviewVersion, '2.1.2');
    expect(PromptState.fromJson(const {}).firstSeen, isNull);
  });
}
