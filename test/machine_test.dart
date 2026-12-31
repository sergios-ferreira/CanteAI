import 'dart:io';

import 'package:canteai/machine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('o Windows entrega um código estável da máquina', () async {
    final first = await readMachine();
    expect(first, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(await readMachine(), first);
  }, skip: !Platform.isWindows);
}
