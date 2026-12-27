import 'constellation_data.dart';

export 'constellation_data.dart' show constellations;

/// A constellation of the player's sky: ten stars, one per level, and the
/// lines between them. Its shape follows the real one, simplified.
class Constellation {
  const Constellation(this.name, this.stars, this.lines);

  /// The Latin name, the same in every language.
  final String name;

  /// Star positions in a 100 x 100 box (y down), in the order they light up.
  final List<(int, int)> stars;

  /// Pairs of indexes into [stars], the earlier star first. Every star but
  /// the first is joined to an earlier one, so each level draws a line.
  final List<(int, int)> lines;

  /// Levels (and stars) per constellation.
  static const size = 10;
}

/// Where a player's journey through the sky stands. It follows from the
/// level alone, so nothing needs saving and every player has their sky from
/// the start.
class SkyProgress {
  const SkyProgress._(this._solved);

  /// The sky of a player whose next level is [currentLevel].
  factory SkyProgress.of(int currentLevel) =>
      SkyProgress._(currentLevel < 1 ? 0 : currentLevel - 1);

  /// Levels solved, one star each.
  final int _solved;

  /// Constellations completed over all rounds.
  int get completed => _solved ~/ Constellation.size;

  /// Stars lit in the constellation being made (0-9).
  int get lit => _solved % Constellation.size;

  /// 0 the first time through the sky; from 1 on it is lit again in gold.
  int get round => completed ~/ constellations.length;

  /// The index of the constellation being made.
  int get index => completed % constellations.length;

  Constellation get current => constellations[index];

  /// Stars lit in constellation [i] in this [round].
  int litIn(int i) => i < index
      ? Constellation.size
      : i == index
      ? lit
      : 0;

  /// Whether constellation [i] shines in gold: completed in this round
  /// (from the second on).
  bool isGolden(int i) => round > 0 && i < index;
}

/// What solving a level for the first time lights: one star of one
/// constellation.
class NewStar {
  /// The star that [level] lights.
  NewStar.ofLevel(int level)
    : index = (level - 1) % Constellation.size,
      constellation =
          ((level - 1) ~/ Constellation.size) % constellations.length,
      round = (level - 1) ~/ (Constellation.size * constellations.length);

  /// Its place in [Constellation.stars].
  final int index;

  /// The index of its constellation.
  final int constellation;

  /// See [SkyProgress.round].
  final int round;

  /// Whether it is the last star of its constellation.
  bool get completes => index == Constellation.size - 1;

  /// The chapter of the story it ends (0-7), or `null`: every
  /// [chapterSize]th constellation of the first round ends one.
  int? get chapter =>
      completes && round == 0 && (constellation + 1) % chapterSize == 0
      ? constellation ~/ chapterSize
      : null;

  /// Constellations per chapter of the story.
  static const chapterSize = 5;
}
