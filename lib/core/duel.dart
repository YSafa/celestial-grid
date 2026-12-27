/// A solved level sent to a friend as a link: "I solved level 84 in 1:12,
/// beat me". The level number is all it takes to build the same puzzle on
/// any phone, so the friend need not have reached that level.
///
/// The numbers in a link can be edited by anyone, so a duel is only for fun:
/// it never touches progress, star dust or a leaderboard.
class Duel {
  const Duel({required this.level, required this.time, required this.moves});

  final int level;

  /// The sender's play time, in whole seconds.
  final Duration time;

  /// The sender's moves.
  final int moves;

  /// The website the links point to; the app opens them on Android (see the
  /// intent filter in AndroidManifest.xml), a browser shows docs/duel/.
  static const host = 'ysafa.github.io';
  static const path = '/celestial-grid/duel/';

  /// Largest values a link may have; anything beyond is not from the game.
  static const _maxLevel = 99999, _maxSeconds = 359999, _maxMoves = 9999;

  /// The link, e.g. `https://ysafa.github.io/celestial-grid/duel/?l=84&t=72&m=40`.
  Uri get link => Uri.https(host, path, {
    'l': '$level',
    't': '${time.inSeconds}',
    'm': '$moves',
  });

  /// Reads a [link], or returns `null` when it is not (a sensible) one.
  static Duel? tryParse(String link) {
    final uri = Uri.tryParse(link);
    if (uri == null || uri.host != host) return null;
    if (uri.path != path && '${uri.path}/' != path) return null;
    int? number(String key, int max) {
      final value = int.tryParse(uri.queryParameters[key] ?? '');
      return value != null && value >= 1 && value <= max ? value : null;
    }

    final level = number('l', _maxLevel);
    final seconds = number('t', _maxSeconds);
    final moves = number('m', _maxMoves);
    if (level == null || seconds == null || moves == null) return null;
    return Duel(
      level: level,
      time: Duration(seconds: seconds),
      moves: moves,
    );
  }

  /// Whether a solve in [other] is at least as fast (whole seconds).
  bool isBeatenBy(Duration other) => other.inSeconds <= time.inSeconds;

  @override
  bool operator ==(Object other) =>
      other is Duel &&
      other.level == level &&
      other.time == time &&
      other.moves == moves;

  @override
  int get hashCode => Object.hash(level, time, moves);
}
