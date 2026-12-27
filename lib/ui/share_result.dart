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
    return ShareCard(
      title: s.upper(s.daily),
      subtitle: [_date(context), ?difficulty].join(' · '),
      time: formatDuration(time),
      moves: '${s.moves}: $moves',
      badge: helpers == 0 ? s.noHelpersBadge : null,
      streak: streak > 1 ? '${s.streakTitle}: ${s.streakDays(streak)}' : null,
    );
  }
}

/// Shares [result] as a picture with a caption (see [shareCard]).
Future<void> shareDaily(
  BuildContext context,
  WidgetRef ref,
  DailyShare result,
) => shareCard(
  context,
  ref,
  card: result.card(context),
  caption: result.caption(context),
  fullText: result.fullText(context),
);

/// Shares [card] as a picture with [caption], or only [fullText] if the
/// picture cannot be made.
Future<void> shareCard(
  BuildContext context,
  WidgetRef ref, {
  required ShareCard card,
  required String caption,
  required String fullText,
}) async {
  final share = ref.read(shareSheetProvider);
  Uint8List? image;
  try {
    image = await ref.read(shareImageProvider)(context, card);
  } on Object catch (e) {
    debugPrint('Share picture failed: $e');
  }
  await share(image == null ? fullText : caption, image: image);
}

/// The square picture of a daily result or a duel, in the player's own colours and
/// star and moon shapes.
class ShareCard extends StatelessWidget {
  const ShareCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.time,
    required this.moves,
    this.badge,
    this.streak,
    this.callout,
  });

  /// Drawn at three times this size: 1080 x 1080 pixels.
  static const size = Size.square(360);

  final String title;
  final String subtitle;
  final String time;
  final String moves;
  final String? badge;
  final String? streak;

  /// A last line that stands out ("Beat me!").
  final String? callout;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    /// One line that shrinks instead of wrapping (long languages).
    Widget line(Widget child) => FittedBox(fit: BoxFit.scaleDown, child: child);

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
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Container(
            decoration: BoxDecoration(
              color: c.glassFill,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: c.glassBorder),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            // Scripts with tall lines (Urdu, Burmese...) shrink to fit.
            child: LayoutBuilder(
              builder: (context, box) => FittedBox(
                fit: BoxFit.scaleDown,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: box.maxWidth,
                    maxWidth: box.maxWidth,
                    minHeight: box.maxHeight,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      line(const GradientTitle(appTitle, size: 24)),
                      const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox.square(
                            dimension: 64,
                            child: SymbolView(CellSymbol.star, scale: 0.85),
                          ),
                          SizedBox(width: 12),
                          SizedBox.square(
                            dimension: 64,
                            child: SymbolView(CellSymbol.moon, scale: 0.85),
                          ),
                        ],
                      ),
                      Column(
                        children: [
                          line(
                            Text(
                              title,
                              style: AppTheme.text(
                                size: 13,
                                weight: 500,
                                spacing: 0.15,
                                color: c.textStrong,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          line(
                            Text(
                              subtitle,
                              style: AppTheme.text(
                                size: 13,
                                color: c.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        time,
                        style: AppTheme.monoText(size: 56, color: c.cyan),
                      ),
                      line(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              moves,
                              style: AppTheme.text(size: 15, color: c.purple),
                            ),
                            if (badge != null) ...[
                              const SizedBox(width: 12),
                              Icon(
                                Icons.star_rounded,
                                size: 18,
                                color: c.amber,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                badge!,
                                style: AppTheme.text(size: 15, color: c.amber),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (callout != null)
                        line(
                          Text(
                            callout!,
                            style: AppTheme.text(
                              size: 18,
                              weight: 500,
                              color: c.amber,
                            ),
                          ),
                        ),
                      if (streak != null)
                        line(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.local_fire_department_outlined,
                                size: 18,
                                color: c.rose,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                streak!,
                                style: AppTheme.text(size: 15, color: c.rose),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
