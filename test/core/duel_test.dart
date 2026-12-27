import 'package:binario/core/duel.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const duel = Duel(level: 84, time: Duration(seconds: 72), moves: 40);

  test('a link carries the level, time and moves', () {
    expect(
      '${duel.link}',
      'https://ysafa.github.io/celestial-grid/duel/?l=84&t=72&m=40',
    );
    expect(Duel.tryParse('${duel.link}'), duel);
    // Some apps drop the last slash or add their own parameters.
    expect(
      Duel.tryParse(
        'https://ysafa.github.io/celestial-grid/duel?l=84&t=72&m=40&fbclid=x',
      ),
      duel,
    );
  });

  test('anything else is not a duel', () {
    for (final link in [
      '/',
      '',
      '::not a link::',
      'https://example.com/celestial-grid/duel/?l=84&t=72&m=40',
      'https://ysafa.github.io/celestial-grid/privacy-policy',
      'https://ysafa.github.io/celestial-grid/duel/',
      'https://ysafa.github.io/celestial-grid/duel/?l=0&t=72&m=40',
      'https://ysafa.github.io/celestial-grid/duel/?l=-4&t=72&m=40',
      'https://ysafa.github.io/celestial-grid/duel/?l=x&t=72&m=40',
      'https://ysafa.github.io/celestial-grid/duel/?l=999999999&t=72&m=40',
    ]) {
      expect(Duel.tryParse(link), isNull, reason: link);
    }
  });

  test('the same second is enough to win', () {
    expect(duel.isBeatenBy(const Duration(milliseconds: 72900)), isTrue);
    expect(duel.isBeatenBy(const Duration(seconds: 73)), isFalse);
  });
}
