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
}
