import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/constellations.dart';
import '../core/duel.dart';
import '../core/model.dart';
import '../game/economy.dart';
import '../game/free_game.dart';
import '../game/game_controller.dart';
import 'app.dart';
import 'game_screen.dart';
import 'l10n.dart';
import 'theme/app_colors.dart';
import 'theme/app_theme.dart';
import 'widgets/constellation_view.dart';
import 'widgets/glass.dart';
import 'widgets/symbol_view.dart';

/// Opens [level]: shows the [LoadingScreen] while the level is built in the
/// background, then the game screen. With [replace] the loading screen
/// takes the place of the current page (next level from the win screen,
/// level after the tutorial). [newStar] is the star the level just solved
/// lights, shown on the way.
void openLevel(
  NavigatorState navigator,
  int level, {
  bool replace = false,
  NewStar? newStar,
}) {
  final route = fadeRoute<void>(LoadingScreen(level: level, newStar: newStar));
  replace ? navigator.pushReplacement(route) : navigator.push(route);
}

/// A short screen between the menu and a level, shown while the level is
/// generated off the UI thread, so the page transition never stutters: a star
/// and a moon circling with the level number.
///
/// After a first solve ([newStar]) the won star flies to its place in the
/// player's constellation instead; the last one completes it, with its name,
/// the reward and sometimes a line of the story. A tap skips it.
///
/// It stays at least [minimumTime] so it reads as a calm pause rather than a
/// flicker, then starts the level and replaces itself with the game screen.
class LoadingScreen extends ConsumerStatefulWidget {
  const LoadingScreen({super.key, required this.level, this.newStar})
    : duel = null;

  /// Opens the level of a friend's [duel] as a free game.
  LoadingScreen.duel(Duel this.duel, {super.key})
    : level = duel.level,
      newStar = null;

  final int level;

  /// The duel to play, or `null` for a level.
  final Duel? duel;

  /// The star to light on the way, if any.
  final NewStar? newStar;

  static const minimumTime = Duration(milliseconds: 400);

  /// How long the star takes to its place, line included.
  static const flight = Duration(milliseconds: 1800);

  /// How long a completed constellation stays, and with a line of the story.
  static const completedTime = Duration(milliseconds: 2600);
  static const storyTime = Duration(milliseconds: 5500);

  @override
  ConsumerState<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends ConsumerState<LoadingScreen>
    with TickerProviderStateMixin {
  /// Drives the circling symbols, or the star's flight.
  late final AnimationController _motion;

  /// Completed when the screen was seen long enough, or tapped away.
  final _seen = Completer<void>();
  Timer? _timer;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final star = widget.newStar;
    if (star == null) {
      _motion = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1600),
      )..repeat();
      _stay(LoadingScreen.minimumTime);
    } else {
      // Phones set to "remove animations" see the star in place at once.
      final still = MediaQuery.disableAnimationsOf(context);
      _motion = AnimationController(
        vsync: this,
        duration: LoadingScreen.flight,
        value: still ? 1 : 0,
      )..forward();
      _stay(
        (still ? LoadingScreen.minimumTime : LoadingScreen.flight) +
            (star.chapter != null
                ? LoadingScreen.storyTime
                : star.completes
                ? LoadingScreen.completedTime
                : Duration.zero),
      );
    }
    _load();
  }

  void _stay(Duration time) => _timer = Timer(time, _skip);

  void _skip() {
    if (!_seen.isCompleted) _seen.complete();
  }

  Future<void> _load() async {
    final load = ref.read(levelLoaderProvider)(widget.level);
    await Future.wait([load, _seen.future]);
    final generated = await load;
    if (!mounted) return;
    if (widget.duel case final duel?) {
      ref.read(freeGameProvider.notifier).beginDuel(duel, generated);
      Navigator.of(context)
          .pushReplacement(fadeRoute<void>(const GameScreen(free: true)));
      return;
    }
    ref
        .read(gameControllerProvider.notifier)
        .startLevel(widget.level, generated: generated);
    Navigator.of(context).pushReplacement(fadeRoute<void>(const GameScreen()));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final star = widget.newStar;
    return Scaffold(
      key: const ValueKey('loading-screen'),
      body: star == null
          ? Center(child: _orbit(context))
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _skip,
              child: SafeArea(
                child: Center(
                  child: _NewStarView(
                    star: star,
                    level: widget.level,
                    motion: _motion,
                  ),
                ),
              ),
            ),
    );
  }

  /// The circling star and moon over the level number.
  Widget _orbit(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox.square(
        dimension: 96,
        child: AnimatedBuilder(
          animation: _motion,
          builder: (context, _) {
            final a = _motion.value * 2 * math.pi;
            Widget orbit(CellSymbol symbol, double angle) =>
                Transform.translate(
                  offset: Offset(26 * math.cos(angle), 26 * math.sin(angle)),
                  child: SizedBox.square(
                    dimension: 40,
                    child: SymbolView(symbol, scale: 0.8),
                  ),
                );
            return Stack(
              alignment: Alignment.center,
              children: [
                orbit(CellSymbol.star, a),
                orbit(CellSymbol.moon, a + math.pi),
              ],
            );
          },
        ),
      ),
      const SizedBox(height: 20),
      _LevelName(widget.level),
    ],
  );
}

/// "BÖLÜM 12", the level that comes.
class _LevelName extends StatelessWidget {
  const _LevelName(this.level);

  final int level;

  @override
  Widget build(BuildContext context) => Text(
    context.s.upper(context.s.level(level)),
    style: AppTheme.text(
      size: 18,
      weight: 300,
      spacing: 0.2,
      color: context.colors.textStrong,
    ),
  );
}

/// The won star on its way into the constellation, and what a completed one
/// says.
class _NewStarView extends StatelessWidget {
  const _NewStarView({
    required this.star,
    required this.level,
    required this.motion,
  });

  final NewStar star;
  final int level;
  final Animation<double> motion;

  static const _size = 250.0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final constellation = constellations[star.constellation];
    final chapter = star.chapter;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: _size,
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: motion,
                builder: (context, _) => _sky(constellation),
              ),
            ),
          ),
          const SizedBox(height: 20),
          if (star.completes) ...[
            FittedBox(
              fit: BoxFit.scaleDown,
              child: GradientTitle(
                constellation.name,
                key: const ValueKey('constellation-name'),
                size: 26,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              context.s.constellationDone,
              textAlign: TextAlign.center,
              style: AppTheme.text(size: 15, weight: 500, color: c.amber),
            ),
            const SizedBox(height: 6),
            Text(
              context.s.rewardTokens(
                Economy.milestoneHintTokens,
                Economy.milestoneUndoTokens,
              ),
              textAlign: TextAlign.center,
              style: AppTheme.text(size: 13, color: c.textMuted),
            ),
            if (chapter != null) ...[
              const SizedBox(height: 20),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Text(
                  storyLine(context, chapter),
                  key: const ValueKey('story-line'),
                  textAlign: TextAlign.center,
                  style: AppTheme.text(size: 17, weight: 300, color: c.text),
                ),
              ),
            ],
          ] else
            _LevelName(level),
        ],
      ),
    );
  }

  /// The constellation with the star flying in from below (first part of
  /// [motion]), then its line drawn (the rest).
  Widget _sky(Constellation constellation) {
    final t = motion.value;
    final fly = Curves.easeInOutCubic.transform((t / 0.65).clamp(0, 1));
    final line = ((t - 0.65) / 0.35).clamp(0.0, 1.0);
    final landed = fly >= 1;
    const box = Size.square(_size);
    final target = constellationStar(constellation.stars[star.index], box);
    final at = Offset.lerp(const Offset(_size / 2, _size + 60), target, fly)!;
    final size = 56 - 32 * fly;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: ConstellationView(
            constellation,
            lit: star.index + (landed ? 1 : 0),
            lastLine: line,
            glow: star.completes ? line : 0,
            golden: star.round > 0,
          ),
        ),
        if (!landed)
          Positioned(
            left: at.dx - size / 2,
            top: at.dy - size / 2,
            width: size,
            height: size,
            child: const SymbolView(CellSymbol.star, scale: 0.85),
          ),
      ],
    );
  }
}

/// The line of the story that ends [chapter] (0-7).
String storyLine(BuildContext context, int chapter) {
  final s = context.s;
  return [
    s.story1,
    s.story2,
    s.story3,
    s.story4,
    s.story5,
    s.story6,
    s.story7,
    s.story8,
  ][chapter];
}
