import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/constellations.dart';
import '../game/progress.dart';
import 'l10n.dart';
import 'loading_screen.dart';
import 'theme/app_colors.dart';
import 'theme/app_theme.dart';
import 'widgets/constellation_view.dart';
import 'widgets/glass.dart';

/// The player's sky: all constellations in chapters of five, the completed
/// ones shining, the current one half done, the rest dim. Each finished
/// chapter shows its line of the story. Opens at the current chapter.
class SkyScreen extends ConsumerStatefulWidget {
  const SkyScreen({super.key});

  @override
  ConsumerState<SkyScreen> createState() => _SkyScreenState();
}

class _SkyScreenState extends ConsumerState<SkyScreen> {
  final _currentChapter = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final chapter = _currentChapter.currentContext;
      if (chapter != null) Scrollable.ensureVisible(chapter, alignment: 0.2);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sky = SkyProgress.of(ref.watch(progressProvider).currentLevel);
    final chapters = constellations.length ~/ NewStar.chapterSize;
    final current = sky.index ~/ NewStar.chapterSize;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Row(
                    children: [
                      IconButton(
                        key: const ValueKey('sky-back'),
                        tooltip: context.s.back,
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: Icon(Icons.chevron_left, color: c.textMuted),
                      ),
                      Expanded(
                        child: Text(
                          context.s.upper(context.s.sky),
                          textAlign: TextAlign.center,
                          style: AppTheme.text(
                            size: 18,
                            weight: 300,
                            spacing: 0.15,
                            color: c.textStrong,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 48,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${sky.index}/${constellations.length}',
                            key: const ValueKey('sky-count'),
                            style: AppTheme.monoText(
                              size: 13,
                              color: sky.round > 0 ? c.amber : c.textMuted,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    child: Column(
                      children: [
                        Text(
                          context.s.skyNote,
                          textAlign: TextAlign.center,
                          style: AppTheme.text(size: 12, color: c.textMuted),
                        ),
                        for (var i = 0; i < chapters; i++)
                          _Chapter(
                            key: i == current ? _currentChapter : null,
                            chapter: i,
                            sky: sky,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Five constellations and, once they shine, the story line they tell.
class _Chapter extends StatelessWidget {
  const _Chapter({super.key, required this.chapter, required this.sky});

  final int chapter;
  final SkyProgress sky;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final first = chapter * NewStar.chapterSize;
    final told = sky.completed >= first + NewStar.chapterSize;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: GlassCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            LayoutBuilder(
              builder: (context, box) => Wrap(
                alignment: WrapAlignment.center,
                children: [
                  for (var i = first; i < first + NewStar.chapterSize; i++)
                    SizedBox(
                      width: box.maxWidth / 3,
                      child: _Tile(index: i, sky: sky),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            told
                ? Text(
                    storyLine(context, chapter),
                    key: ValueKey('story-$chapter'),
                    textAlign: TextAlign.center,
                    style: AppTheme.text(size: 14, weight: 300, color: c.text),
                  )
                : Icon(
                    Icons.lock_outline,
                    size: 16,
                    color: c.textMuted.withValues(alpha: 0.5),
                  ),
          ],
        ),
      ),
    );
  }
}

/// One constellation with its name; a tap shows it large.
class _Tile extends StatelessWidget {
  const _Tile({required this.index, required this.sky});

  final int index;
  final SkyProgress sky;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final constellation = constellations[index];
    final lit = sky.litIn(index);
    // On a later round, those still to come keep last round's light.
    final shown = lit == 0 && sky.round > 0 ? Constellation.size : lit;
    return InkWell(
      key: ValueKey('constellation-$index'),
      borderRadius: BorderRadius.circular(12),
      onTap: () => _showLarge(context, constellation, shown),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Column(
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: RepaintBoundary(
                child: ConstellationView(
                  constellation,
                  lit: shown,
                  golden: sky.isGolden(index),
                ),
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                constellation.name,
                style: AppTheme.text(
                  size: 11,
                  color: shown == Constellation.size
                      ? c.text
                      : c.textMuted.withValues(alpha: shown > 0 ? 1 : 0.6),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The constellation over the whole width, with the levels it is made of.
  Future<void> _showLarge(
    BuildContext context,
    Constellation constellation,
    int shown,
  ) => showDialog<void>(
    context: context,
    builder: (context) {
      final c = context.colors;
      final rounds = sky.round * constellations.length;
      final first = (rounds + index) * Constellation.size + 1;
      return AlertDialog(
        key: const ValueKey('constellation-dialog'),
        title: Text(
          constellation.name,
          textAlign: TextAlign.center,
          style: AppTheme.text(size: 20, weight: 300, color: c.textStrong),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: 220,
              child: ConstellationView(
                constellation,
                lit: shown,
                golden: sky.isGolden(index),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '${context.s.levelLabel} $first–${first + Constellation.size - 1}',
              textAlign: TextAlign.center,
              style: AppTheme.text(size: 13, color: c.textMuted),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.s.ok, style: AppTheme.text(color: c.cyan)),
          ),
        ],
      );
    },
  );
}

/// The menu's way to the sky, above the title: the constellation being made,
/// small, with its name and stars.
class SkyMenuButton extends ConsumerWidget {
  const SkyMenuButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final sky = SkyProgress.of(
      ref.watch(progressProvider.select((p) => p.currentLevel)),
    );
    return Tooltip(
      message: context.s.sky,
      child: InkWell(
        key: const ValueKey('sky-button'),
        borderRadius: BorderRadius.circular(16),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              SizedBox.square(
                dimension: 72,
                child: RepaintBoundary(
                  child: ConstellationView(
                    sky.current,
                    lit: sky.lit,
                    golden: sky.round > 0,
                  ),
                ),
              ),
              Text(
                '${sky.current.name} · ${sky.lit}/${Constellation.size}',
                style: AppTheme.text(size: 11, color: c.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
