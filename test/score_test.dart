import 'dart:math';

import 'package:canteai/sing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('infantil nunca tira menos de 80', () {
    final random = Random(1);
    final kids = [for (var i = 0; i < 2000; i++) drawScore('Infantil', random)];
    expect(kids.reduce(min), 80);
    expect(kids.reduce(max), 100);
    final others = [for (var i = 0; i < 2000; i++) drawScore('Pagode', random)];
    expect(others.reduce(min), lessThan(80));
  });

  test('encerrar antes do fim dá no máximo 20', () {
    final random = Random(1);
    final scores = [for (var i = 0; i < 2000; i++) drawQuitScore(random)];
    expect(scores.reduce(min), 0);
    expect(scores.reduce(max), 20);
  });

  test('a cada três músicas sai uma nota de cada faixa', () {
    final random = Random(7);
    int band(int score) => score < 55 ? 0 : (score < 80 ? 1 : 2);
    resetScores();
    for (var round = 0; round < 200; round++) {
      final scores = [for (final s in ['Ana', 'Beto', 'Caio']) drawScore('Pagode', random, s)];
      expect(scores.map(band).toSet(), {0, 1, 2});
      expect(scores.reduce(min), greaterThanOrEqualTo(30));
    }
  });
}
