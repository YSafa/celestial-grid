import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/constellations.dart';
import '../theme/app_colors.dart';

/// Draws a [constellation] with its first [lit] stars shining and the lines
/// between them; the rest is only hinted at. Fills its (square) box.
class ConstellationView extends StatelessWidget {
  const ConstellationView(
    this.constellation, {
    super.key,
    required this.lit,
    this.lastLine = 1,
    this.glow = 0,
    this.golden = false,
  });

  final Constellation constellation;

  /// How many stars shine, in the constellation's order.
  final int lit;

  /// How far the lines to the last lit star are drawn, 0-1.
  final double lastLine;

  /// Extra shine of the whole figure, 0-1 (when it is completed).
  final double glow;

  /// Lit again on a later round: gold instead of the usual colours.
  final bool golden;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return CustomPaint(
      painter: _ConstellationPainter(
        constellation: constellation,
        lit: lit,
        lastLine: lastLine,
        glow: glow,
        star: golden ? c.amber : c.star,
        line: golden ? c.amber : c.cyan,
        dim: c.textMuted,
      ),
      child: const SizedBox.expand(),
    );
  }
}

/// Where [star] of a constellation is drawn in a box of [size].
Offset constellationStar((int, int) star, Size size) =>
    Offset(star.$1 / 100 * size.width, star.$2 / 100 * size.height);

class _ConstellationPainter extends CustomPainter {
  _ConstellationPainter({
    required this.constellation,
    required this.lit,
    required this.lastLine,
    required this.glow,
    required this.star,
    required this.line,
    required this.dim,
  });

  final Constellation constellation;
  final int lit;
  final double lastLine;
  final double glow;
  final Color star;
  final Color line;
  final Color dim;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.shortestSide / 100;
    final at = [
      for (final s in constellation.stars) constellationStar(s, size),
    ];
    // Grows with the box, but stays fine when it is large.
    final thin = (unit * 0.9).clamp(0.6, 1.4);
    for (final (a, b) in constellation.lines) {
      final shines = b < lit;
      canvas.drawLine(
        at[a],
        at[b],
        Paint()
          ..color = dim.withValues(alpha: 0.12)
          ..strokeWidth = thin,
      );
      if (!shines) continue;
      final reach = b == lit - 1 ? lastLine : 1.0;
      if (reach <= 0) continue;
      canvas.drawLine(
        at[a],
        Offset.lerp(at[a], at[b], reach)!,
        Paint()
          ..color = line.withValues(alpha: 0.55 + 0.4 * glow)
          ..strokeWidth = thin * (1 + 0.6 * glow),
      );
    }
    for (var i = 0; i < at.length; i++) {
      if (i >= lit) {
        canvas.drawCircle(
          at[i],
          math.max(0.8, unit * 1.5),
          Paint()..color = dim.withValues(alpha: 0.4),
        );
        continue;
      }
      // A soft halo without a blur filter, which weak phones draw slowly.
      final halo = unit * (6 + 3 * glow);
      canvas
        ..drawCircle(
          at[i],
          halo,
          Paint()
            ..shader = RadialGradient(
              colors: [
                star.withValues(alpha: 0.5 + 0.3 * glow),
                star.withValues(alpha: 0.14 + 0.08 * glow),
                star.withValues(alpha: 0),
              ],
              stops: const [0, 0.5, 1],
            ).createShader(Rect.fromCircle(center: at[i], radius: halo)),
        )
        ..drawCircle(
          at[i],
          (unit * 2.6).clamp(1.2, 4.5),
          Paint()..color = star,
        );
    }
  }

  @override
  bool shouldRepaint(_ConstellationPainter old) =>
      old.constellation != constellation ||
      old.lit != lit ||
      old.lastLine != lastLine ||
      old.glow != glow ||
      old.star != star ||
      old.line != line ||
      old.dim != dim;
}
