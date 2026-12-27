import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../storage/game_storage.dart';
import '../version.dart';
import 'game_controller.dart';
import 'progress.dart';

/// Whether the store has something newer than the running app.
enum UpdateStatus {
  /// Nothing newer, or the store cannot tell (offline, not from Play).
  none,

  /// A newer version can be downloaded.
  available,

  /// A newer version was downloaded and waits to be installed.
  downloaded,
}

/// Updates the app from the store while the player keeps playing. Nothing
/// here throws: without a store (Windows, GBox, installed by hand) there is
/// simply no update.
abstract interface class UpdateService {
  Future<UpdateStatus> check();

  /// Shows the store's own "update?" window and downloads in the background
  /// after a yes. Call [check] first. Completes with `true` once the update
  /// is downloaded, `false` when the player said no or it failed.
  Future<bool> download();

  /// Installs the downloaded update, which closes the app: only call it
  /// when the player left the app.
  void install();
}

/// Asks for a rating with the store's own window, inside the app. The store
/// decides whether it really shows and never tells. Nothing here throws.
abstract interface class ReviewService {
  Future<bool> available();
  Future<void> request();
}

/// The update service in use; `main` puts the Google Play one in.
final updateServiceProvider = Provider<UpdateService>(
  (ref) => FakeUpdateService(),
);

/// The review service in use; `main` puts the Google Play one in.
final reviewServiceProvider = Provider<ReviewService>(
  (ref) => FakeReviewService(isAvailable: false),
);

/// When the player may be asked to update or to rate the game. Kept calm:
/// never during a level, rarely, and never two questions at once.
abstract final class PromptRules {
  /// Days before the update window comes back after it was shown.
  static const updateEveryDays = 3;

  /// Levels solved before a review is asked for.
  static const reviewSolves = 15;

  /// Days of having the game before a review is asked for.
  static const reviewDays = 3;
}

/// Remembers when the update and review windows were shown (`prompts.v1`).
final promptsProvider = NotifierProvider<PromptsController, PromptState>(
  PromptsController.new,
);

/// Applies [PromptRules]. Showing the windows is up to the screens, with
/// [UpdateService] and [ReviewService].
class PromptsController extends Notifier<PromptState> {
  @override
  PromptState build() {
    final storage = ref.read(storageProvider);
    final saved = storage.loadPrompts();
    if (saved.firstSeen != null) return saved;
    final first = saved.copyWith(firstSeen: _now());
    storage.savePrompts(first);
    return first;
  }

  DateTime _now() => ref.read(clockProvider)();

  /// Whether the update window may be shown again.
  bool get updateDue {
    final asked = state.updateAskedAt;
    return asked == null || _daysSince(asked) >= PromptRules.updateEveryDays;
  }

  void updateAsked() => _save(state.copyWith(updateAskedAt: _now()));

  /// Whether a good moment now should ask for a review: once per app
  /// version, and only players who know the game.
  bool get reviewDue =>
      state.reviewVersion != appVersion &&
      ref.read(progressProvider).solvedCount >= PromptRules.reviewSolves &&
      _daysSince(state.firstSeen!) >= PromptRules.reviewDays;

  void reviewAsked() => _save(state.copyWith(reviewVersion: appVersion));

  /// Full days since [time]. A clock that was set back counts as none.
  int _daysSince(DateTime time) => _now().difference(time).inDays;

  void _save(PromptState prompts) {
    state = prompts;
    ref.read(storageProvider).savePrompts(prompts);
  }
}

/// An [UpdateService] without a store, for Windows and tests.
class FakeUpdateService implements UpdateService {
  FakeUpdateService({this.status = UpdateStatus.none, this.accepts = true});

  UpdateStatus status;

  /// What the player answers in the store's window.
  bool accepts;

  int downloads = 0;
  int installs = 0;

  @override
  Future<UpdateStatus> check() async => status;

  @override
  Future<bool> download() async {
    downloads++;
    if (accepts) status = UpdateStatus.downloaded;
    return accepts;
  }

  @override
  void install() => installs++;
}

/// A [ReviewService] that only counts, for Windows and tests.
class FakeReviewService implements ReviewService {
  FakeReviewService({this.isAvailable = true});

  bool isAvailable;
  int requests = 0;

  @override
  Future<bool> available() async => isAvailable;

  @override
  Future<void> request() async => requests++;
}
