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
}
