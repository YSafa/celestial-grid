import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show MaterialLocalizations;
import 'package:share_plus/share_plus.dart';

import '../core/daily.dart';
import 'l10n.dart';

/// The game's page on Google Play, at the end of shared texts.
const storeLink =
    'https://play.google.com/store/apps/details?id=com.ysafa.binario';

/// Opens the phone's share sheet with a text. Replaced in tests.
final shareTextProvider = Provider<Future<void> Function(String text)>(
  (ref) => (text) async {
    try {
      await SharePlus.instance.share(ShareParams(text: text));
    } on Object catch (e) {
      debugPrint('Sharing failed: $e');
    }
  },
);

/// The text shared after solving the daily puzzle of [day]: the date, the
/// time, moves, "no helpers", the streak and the game's store link. Nothing
/// of the board, whose stars and moons would be the answer. The emoji are
/// added here, not in the translations.
String dailyShareText(
  BuildContext context, {
  required DailyDay day,
  required Duration time,
  required int moves,
  required int helpers,
  required int streak,
}) {
  final s = context.s;
  final date = MaterialLocalizations.of(context).formatShortMonthDay(day.start);
  return [
    '$appTitle · ${s.daily} · $date',
    [
      '⏱ ${formatDuration(time)}',
      '${s.moves}: $moves',
      if (helpers == 0) '⭐ ${s.noHelpersBadge}',
    ].join(' · '),
    if (streak > 1) '🔥 ${s.streakTitle}: ${s.streakDays(streak)}',
    storeLink,
  ].join('\n');
}
