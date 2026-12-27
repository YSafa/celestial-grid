import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../game/store_prompts.dart';

/// Wraps the main menu and offers a newer version there: when the app opens
/// or comes back, but only while the menu is the screen in front (never over
/// a level or a dialog). A downloaded update is installed once the player
/// leaves the app from the menu. Not from other screens: a full-screen ad,
/// a purchase or the share sheet also counts as leaving, and installing
/// closes the app.
class UpdateOffer extends ConsumerStatefulWidget {
  const UpdateOffer({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<UpdateOffer> createState() => _UpdateOfferState();
}

class _UpdateOfferState extends ConsumerState<UpdateOffer>
    with WidgetsBindingObserver {
  /// A check or the store's window is open (which itself pauses and resumes
  /// the app).
  bool _busy = false;

  /// An update is downloaded and waits for the player to leave.
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Starts counting the days of [PromptRules].
    ref.read(promptsProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused when _ready && _onTop:
        _ready = false;
        ref.read(updateServiceProvider).install();
      case AppLifecycleState.resumed:
        _check();
      default:
    }
  }

  /// Whether the menu is the screen in front, without a dialog over it.
  bool get _onTop => ModalRoute.of(context)?.isCurrent ?? false;

  Future<void> _check() async {
    if (_busy || _ready || !mounted) return;
    _busy = true;
    try {
      final service = ref.read(updateServiceProvider);
      final status = await service.check();
      if (!mounted) return;
      if (status == UpdateStatus.downloaded) _ready = true;
      if (status != UpdateStatus.available) return;
      final prompts = ref.read(promptsProvider.notifier);
      if (!_onTop || !prompts.updateDue) return;
      prompts.updateAsked();
      _ready = await service.download();
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// How long a win is left alone before the review window may cover it.
const reviewDelay = Duration(milliseconds: 1500);

/// Asks for a review at a good moment (a daily win or a new record), when
/// [PromptsController.reviewDue] says so. [stillShown] tells whether the win
/// is still on screen after [reviewDelay].
Future<void> askForReview(
  WidgetRef ref, {
  required bool Function() stillShown,
}) async {
  if (!ref.read(promptsProvider.notifier).reviewDue) return;
  await Future<void>.delayed(reviewDelay);
  if (!stillShown()) return;
  final service = ref.read(reviewServiceProvider);
  if (!await service.available() || !stillShown()) return;
  ref.read(promptsProvider.notifier).reviewAsked();
  await service.request();
}
