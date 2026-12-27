import 'dart:math' as math;

import 'package:binario/core/constellations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('40 constellations of ten stars, each with its own name', () {
    expect(constellations, hasLength(40));
    expect({for (final c in constellations) c.name}, hasLength(40));
    for (final c in constellations) {
      expect(c.stars, hasLength(Constellation.size), reason: c.name);
      for (final (x, y) in c.stars) {
        expect(x, inInclusiveRange(0, 100), reason: c.name);
        expect(y, inInclusiveRange(0, 100), reason: c.name);
      }
    }
  });

  test('every new star draws a line to an earlier one', () {
    for (final c in constellations) {
      for (final (a, b) in c.lines) {
        expect(a, lessThan(b), reason: c.name);
      }
      expect(
        {for (final (_, b) in c.lines) b},
        {for (var i = 1; i < Constellation.size; i++) i},
        reason: c.name,
      );
    }
  });

  test('no two stars touch', () {
    for (final c in constellations) {
      for (var i = 0; i < c.stars.length; i++) {
        for (var j = 0; j < i; j++) {
          final (x1, y1) = c.stars[i];
          final (x2, y2) = c.stars[j];
          final d = math.sqrt(math.pow(x1 - x2, 2) + math.pow(y1 - y2, 2));
          expect(d, greaterThan(6), reason: '${c.name} $j-$i');
        }
      }
    }
  });

  test('the sky follows from the level', () {
    final fresh = SkyProgress.of(1);
    expect((fresh.completed, fresh.lit, fresh.round), (0, 0, 0));
    // Level 178 is next: 177 solved.
    final sky = SkyProgress.of(178);
    expect((sky.completed, sky.index, sky.lit), (17, 17, 7));
    expect((sky.litIn(16), sky.litIn(17), sky.litIn(18)), (10, 7, 0));
    expect(sky.isGolden(3), isFalse);
    // After 400 levels the sky starts again, in gold.
    final second = SkyProgress.of(413);
    expect((second.round, second.index, second.lit), (1, 1, 2));
    expect((second.isGolden(0), second.isGolden(1)), (true, false));
  });

  test('a level lights its star', () {
    final first = NewStar.ofLevel(1);
    expect((first.constellation, first.index, first.completes), (0, 0, false));
    final tenth = NewStar.ofLevel(10);
    expect((tenth.constellation, tenth.index), (0, 9));
    expect((tenth.completes, tenth.chapter), (true, null));
    expect(NewStar.ofLevel(50).chapter, 0);
    expect(NewStar.ofLevel(400).chapter, 7);
    expect(NewStar.ofLevel(401).round, 1);
    // The story is told once.
    expect(NewStar.ofLevel(450).chapter, isNull);
    expect(NewStar.ofLevel(450).completes, isTrue);
  });
}
