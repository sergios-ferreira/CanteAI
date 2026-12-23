import 'package:canteai/score.dart';
import 'package:canteai/seed_phrases.dart';
import 'package:canteai/youtube.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('faixas de pontuação', () {
    expect(Band.of(0), Band.low);
    expect(Band.of(49), Band.low);
    expect(Band.of(50), Band.mid);
    expect(Band.of(79), Band.mid);
    expect(Band.of(80), Band.high);
    expect(Band.of(100), Band.high);
  });

  test('extrai o ID dos formatos de link', () {
    for (final link in [
      'https://www.youtube.com/watch?v=abcdefghijk&t=10',
      'https://youtu.be/abcdefghijk?si=x',
      'https://m.youtube.com/shorts/abcdefghijk',
      ' https://www.youtube.com/embed/abcdefghijk ',
    ]) {
      expect(youtubeId(link), 'abcdefghijk', reason: link);
    }
    expect(youtubeId('https://vimeo.com/123'), isNull);
    expect(youtubeId('qualquer coisa'), isNull);
    expect(youtubeId('https://youtu.be/curto'), isNull);
  });

  test('dez frases por faixa', () {
    for (final band in Band.values) {
      expect(seedPhrases[band.name], hasLength(10));
    }
  });
}
