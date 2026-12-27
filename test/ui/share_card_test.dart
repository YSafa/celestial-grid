import 'dart:io';
import 'dart:ui' as ui;

import 'package:binario/core/daily.dart';
import 'package:binario/ui/l10n.dart';
import 'package:binario/ui/share_result.dart';
import 'package:binario/ui/theme/app_theme.dart';
import 'package:binario/ui/widget_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Set SHARE_CARD_OUT to a folder to look at the pictures.
final _out = Platform.environment['SHARE_CARD_OUT'];

void main() {
  final result = DailyShare(
    day: DailyDay.of(DateTime.utc(2026, 12, 27)),
    time: const Duration(minutes: 1, seconds: 12),
    moves: 40,
    helpers: 0,
    streak: 5,
    difficulty: 'Orta',
  );

  setUpAll(() async {
    if (_out == null) return;
    // The real fonts, only needed to look at the picture.
    final manifest = File('pubspec.yaml')
        .readAsLinesSync()
        .where((line) => !line.trimLeft().startsWith('#'))
        .join('\n');
    for (final family in RegExp(
      r'- family: (.+)((?:\n(?!\s*- family).*)*)',
    ).allMatches(manifest)) {
      final loader = FontLoader(family[1]!.trim());
      for (final asset in RegExp(r'asset: (\S+)').allMatches(family[2]!)) {
        loader.addFont(
          Future.value(ByteData.sublistView(File(asset[1]!).readAsBytesSync())),
        );
      }
      await loader.load();
    }
    final icons = FontLoader('MaterialIcons')
      ..addFont(
        Future.value(
          ByteData.sublistView(
            File(
              '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/'
              'material_fonts/MaterialIcons-Regular.otf',
            ).readAsBytesSync(),
          ),
        ),
      );
    await icons.load();
  });

  testWidgets('the texts have a style without a Material around', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox.square(
            dimension: 360,
            child: ShareCard(
              title: 'a',
              subtitle: 'b',
              time: '01:12',
              moves: 'd',
              badge: 'e',
              streak: 'f',
            ),
          ),
        ),
      ),
    );
    for (final text in tester.widgetList<RichText>(find.byType(RichText))) {
      expect(text.text.style?.decoration, isNot(TextDecoration.underline));
    }
  });

  for (final (language, dark) in [
    ('tr', true),
    ('de', false),
    ('ar', true),
    // Tall lines and long words.
    ('ur', true),
    ('my', true),
    ('km', true),
    ('ml', true),
  ]) {
    testWidgets('the picture is 1080 x 1080 and fits ($language)', (
      tester,
    ) async {
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(dark: dark),
          locale: localeOfCode(language),
          localizationsDelegates: gameLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
      );
      late Uint8List png;
      late ui.Image image;
      await tester.runAsync(() async {
        png = await widgetToPng(
          context,
          result.card(context),
          size: ShareCard.size,
        );
        final codec = await ui.instantiateImageCodec(png);
        image = (await codec.getNextFrame()).image;
      });
      expect((image.width, image.height), (1080, 1080));
      image.dispose();
      if (_out != null) File('$_out/card_$language.png').writeAsBytesSync(png);
      // An overflow while drawing off screen is reported here.
      expect(tester.takeException(), isNull);
    });
  }
}
