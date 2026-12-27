import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/duel.dart';
import '../game/game_controller.dart';
import 'app.dart';
import 'l10n.dart';
import 'loading_screen.dart';
import 'share_result.dart';
import 'sound.dart';
import 'theme/app_colors.dart';
import 'theme/app_theme.dart';
import 'widgets/glass.dart';

/// The duel link the app was opened with, until it was offered to the
/// player; `null` when there is none.
final incomingDuelProvider = NotifierProvider<IncomingDuel, Duel?>(
  IncomingDuel.new,
);

/// Hands the duel links that open the app to the main menu.
class IncomingDuel extends Notifier<Duel?> {
  @override
  Duel? build() => _pending;

  /// A link that came before the app was built.
  static Duel? _pending;

  static IncomingDuel? _live;

  /// Starts listening for links; call before `runApp`. The engine hands the
  /// link that started the app over as the first route, later ones as route
  /// changes. The app has no named routes, so anything that is not a duel is
  /// ignored.
  static void listen() {
    final binding = WidgetsBinding.instance;
    _pending = Duel.tryParse(binding.platformDispatcher.defaultRouteName);
    binding.addObserver(_LinkObserver());
  }

  void _offer(Duel duel) => state = duel;

  /// Forgets the duel: it was offered.
  void clear() {
    _pending = null;
    state = null;
  }
}

class _LinkObserver with WidgetsBindingObserver {
  @override
  Future<bool> didPushRouteInformation(RouteInformation information) async {
    final duel = Duel.tryParse(information.uri.toString());
    if (duel == null) return false;
    final live = IncomingDuel._live;
    live == null ? IncomingDuel._pending = duel : live._offer(duel);
    return true;
  }
}

/// Wraps the main menu and asks "beat your friend?" over whatever is on
/// screen when a duel link opens the app.
class DuelInvites extends ConsumerStatefulWidget {
  const DuelInvites({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<DuelInvites> createState() => _DuelInvitesState();
}

class _DuelInvitesState extends ConsumerState<DuelInvites> {
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    IncomingDuel._live = ref.read(incomingDuelProvider.notifier);
    WidgetsBinding.instance.addPostFrameCallback((_) => _ask());
  }

  @override
  void dispose() {
    IncomingDuel._live = null;
    super.dispose();
  }

  Future<void> _ask() async {
    if (_asking || !mounted) return;
    final duel = ref.read(incomingDuelProvider);
    if (duel == null) return;
    _asking = true;
    ref.read(incomingDuelProvider.notifier).clear();
    final navigator = Navigator.of(context);
    final accepted = await showDuelInvite(context, duel);
    _asking = false;
    if (!accepted || !mounted) return;
    playSfx(ref, Sfx.click);
    // Leaves an open level or daily, which stay saved.
    ref.read(gameControllerProvider.notifier).pause();
    navigator
      ..popUntil((route) => route.isFirst)
      ..push(fadeRoute<void>(LoadingScreen.duel(duel)));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(incomingDuelProvider, (_, duel) {
      if (duel != null) _ask();
    });
    return widget.child;
  }
}

/// "Your friend solved level 84 in 01:12. Can you beat them?": returns
/// whether the player wants to play.
Future<bool> showDuelInvite(BuildContext context, Duel duel) async {
  final yes = await showDialog<bool>(
    context: context,
    builder: (context) {
      final c = context.colors;
      return AlertDialog(
        key: const ValueKey('duel-invite'),
        icon: Icon(Icons.sports_score_outlined, color: c.amber, size: 36),
        title: Text(
          context.s.upper(context.s.duel),
          textAlign: TextAlign.center,
          style: AppTheme.text(
            size: 18,
            weight: 300,
            spacing: 0.15,
            color: c.textStrong,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.s.duelInvite(duel.level, formatDuration(duel.time)),
              textAlign: TextAlign.center,
              style: AppTheme.text(size: 15, color: c.text),
            ),
            const SizedBox(height: 12),
            Text(
              context.s.freePlayNote,
              textAlign: TextAlign.center,
              style: AppTheme.text(size: 12, color: c.textMuted),
            ),
          ],
        ),
        actions: [
          TextButton(
            key: const ValueKey('duel-no'),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              context.s.cancel,
              style: AppTheme.text(color: c.textMuted),
            ),
          ),
          TextButton(
            key: const ValueKey('duel-yes'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              context.s.dailyStart,
              style: AppTheme.text(color: c.cyan),
            ),
          ),
        ],
      );
    },
  );
  return yes ?? false;
}

/// Shares [duel] (the player's own solve) as a picture with its link.
Future<void> shareDuel(BuildContext context, WidgetRef ref, Duel duel) {
  final s = context.s;
  final time = formatDuration(duel.time);
  final text = '$appTitle · ${s.duelShare(duel.level, time)}\n${duel.link}';
  return shareCard(
    context,
    ref,
    card: ShareCard(
      title: s.upper(s.duel),
      subtitle: s.level(duel.level),
      time: time,
      moves: '${s.moves}: ${duel.moves}',
      callout: s.duelBeatMe,
    ),
    caption: text,
    fullText: text,
  );
}

/// Under the win panel of a duel: who was faster.
class DuelResultBox extends StatelessWidget {
  const DuelResultBox({super.key, required this.duel, required this.time});

  final Duel duel;

  /// The player's own time.
  final Duration time;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final won = duel.isBeatenBy(time);
    final theirs = formatDuration(duel.time);
    return GlassCard(
      key: ValueKey(won ? 'duel-won' : 'duel-lost'),
      padding: const EdgeInsets.all(16),
      child: Text(
        won ? context.s.duelWon(theirs) : context.s.duelLost(theirs),
        textAlign: TextAlign.center,
        style: AppTheme.text(
          size: 15,
          weight: 500,
          color: won ? c.amber : c.text,
        ),
      ),
    );
  }
}
