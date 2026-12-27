import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../core/daily.dart';
import '../core/model.dart';
import 'l10n.dart';
import 'theme/app_colors.dart';
import 'theme/app_theme.dart';
import 'widget_image.dart';
import 'widgets/glass.dart';
import 'widgets/symbol_view.dart';
import 'widgets/win_panel.dart';

/// The game's page on Google Play, at the end of shared texts.
const storeLink =
    'https://play.google.com/store/apps/details?id=com.ysafa.binario';

/// Opens the phone's share sheet with [text] and, if given, a PNG [image].
typedef ShareSheet = Future<void> Function(String text, {Uint8List? image});

/// The share sheet in use. Replaced in tests.
final shareSheetProvider = Provider<ShareSheet>(
  (ref) => (text, {image}) async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: text,
          files: image == null
              ? null
              : [XFile.fromData(image, mimeType: 'image/png')],
          fileNameOverrides: image == null ? null : ['celestial-grid.png'],
        ),
      );
    } on Object catch (e) {
      debugPrint('Sharing failed: $e');
    }
  },
);

/// Draws a [ShareCard] into a PNG. Replaced in tests.
final shareImageProvider =
    Provider<Future<Uint8List> Function(BuildContext context, ShareCard card)>(
      (ref) =>
          (context, card) => widgetToPng(context, card, size: ShareCard.size),
    );

/// A solved daily puzzle as the player shares it. Holds nothing of the
/// board: its stars and moons would be the answer.
class DailyShare {
  const DailyShare({
    required this.day,
    required this.time,
    required this.moves,
    required this.helpers,
    required this.streak,
    this.difficulty,
  });

  final DailyDay day;
  final Duration time;
  final int moves;

  /// Hints and undos used.
  final int helpers;

  /// The daily streak with this solve; shown from two days on.
  final int streak;

  /// The puzzle's difficulty in the player's language.
  final String? difficulty;

  String _date(BuildContext context) =>
      MaterialLocalizations.of(context).formatShortMonthDay(day.start);

  /// The text next to the picture: what it is, and the store link (which
  /// only text can make tappable).
  String caption(BuildContext context) =>
      '$appTitle · ${context.s.daily} · ${_date(context)}\n$storeLink';

  /// Everything in words, for when the picture cannot be made. The emoji are
  /// added here, not in the translations.
  String fullText(BuildContext context) {
    final s = context.s;
    return [
      '$appTitle · ${s.daily} · ${_date(context)}',
      [
        '⏱ ${formatDuration(time)}',
        '${s.moves}: $moves',
        if (helpers == 0) '⭐ ${s.noHelpersBadge}',
      ].join(' · '),
      if (streak > 1) '🔥 ${s.streakTitle}: ${s.streakDays(streak)}',
      storeLink,
    ].join('\n');
  }

  /// The picture. Takes its texts from [context], as it is drawn outside the
  /// app's own widgets.
  ShareCard card(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    return ShareCard(
      title: s.upper(s.winTitle),
      subtitle: [s.daily, _date(context), ?difficulty].join(' · '),
      rows: [
        (Icons.timer_outlined, s.upper(s.time), formatDuration(time), c.cyan),
        (Icons.tag, s.upper(s.moves), '$moves', c.purple),
        if (streak > 1)
          (
            Icons.local_fire_department_outlined,
            s.upper(s.streakTitle),
            '$streak',
            c.rose,
          ),
      ],
      badge: helpers == 0 ? s.noHelpersBadge : null,
    );
  }
}

/// Shares [result] as a picture with a caption, or only as text if the
/// picture cannot be made.
Future<void> shareDaily(
  BuildContext context,
  WidgetRef ref,
  DailyShare result,
) async {
  final share = ref.read(shareSheetProvider);
  final caption = result.caption(context);
  final fullText = result.fullText(context);
  Uint8List? image;
  try {
    image = await ref.read(shareImageProvider)(context, result.card(context));
  } on Object catch (e) {
    debugPrint('Share picture failed: $e');
  }
  await share(image == null ? fullText : caption, image: image);
}

/// The picture of a daily result: the design's win panel (glowing star,
/// "puzzle solved", glass rows) under the game's title, in the player's own
/// colours and star shape.
class ShareCard extends StatelessWidget {
  const ShareCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.rows,
    this.badge,
  });

  /// Drawn at three times this size: 1080 x 1350 pixels.
  static const size = Size(360, 450);

  final String title;
  final String subtitle;

  /// Icon, label (already in capitals), value and the value's colour.
  final List<(IconData, String, String, Color)> rows;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    /// One line that shrinks instead of wrapping (long languages).
    Widget line(Widget child) => FittedBox(fit: BoxFit.scaleDown, child: child);

    /// The design's blurred colour discs behind the panel.
    Widget blob(Alignment at, Color color) => Align(
      alignment: at,
      child: SizedBox.square(
        dimension: 260,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              colors: [
                color.withValues(alpha: 0.16),
                color.withValues(alpha: 0),
              ],
            ),
          ),
        ),
      ),
    );

    // No Material above it off screen: without this one Flutter marks the
    // texts with its yellow "no style" underline.
    return Material(
      type: MaterialType.transparency,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.topCenter,
            radius: 1.4,
            colors: c.backgroundGradient,
            stops: const [0, 0.5, 1],
          ),
        ),
        child: Stack(
          children: [
            blob(const Alignment(-0.9, -0.6), c.cyan),
            blob(const Alignment(0.9, 0.7), c.purple),
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                child: Column(
                  children: [
                    line(const GradientTitle(appTitle, size: 24)),
                    const SizedBox(height: 18),
                    Expanded(
                      child: Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: c.overlay,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: c.glassBorder),
                        ),
                        padding: const EdgeInsets.all(20),
                        // Scripts with tall lines (Urdu, Burmese...) shrink.
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: SizedBox(
                            width: 278,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox.square(
                                  dimension: 56,
                                  child: SymbolView(
                                    CellSymbol.star,
                                    scale: 0.85,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                line(
                                  Text(
                                    title,
                                    style: AppTheme.text(
                                      size: 26,
                                      weight: 300,
                                      spacing: 0.12,
                                      color: c.textStrong,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                line(
                                  Text(
                                    subtitle,
                                    style: AppTheme.text(
                                      size: 13,
                                      color: c.textMuted,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 18),
                                for (final (icon, label, value, color) in rows)
                                  WinStatRow(
                                    icon: icon,
                                    label: label,
                                    value: value,
                                    color: color,
                                  ),
                                if (badge != null) ...[
                                  const SizedBox(height: 4),
                                  line(
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.star_rounded,
                                          size: 18,
                                          color: c.amber,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          badge!,
                                          style: AppTheme.text(
                                            size: 14,
                                            weight: 500,
                                            color: c.amber,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
