import 'package:canteai/db.dart';
import 'package:canteai/license.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('demonstração: 3 músicas por dia; com chave, sem limite', () async {
    await Db.open(path: inMemoryDatabasePath);
    addTearDown(Db.instance.close);
    final day = DateTime(2026, 12, 31, 20);

    for (var i = 0; i < demoSongsPerDay; i++) {
      expect(await canSing(day), isTrue);
      await countSong(day);
    }
    expect(await canSing(day), isFalse);
    // Voltar o relógio não libera; o dia seguinte sim.
    expect(await canSing(DateTime(2026, 12, 30)), isFalse);
    expect(await canSing(DateTime(2027, 1, 1)), isTrue);

    await Db.instance.setSetting('vip', 'Sérgio');
    expect(await canSing(day), isTrue);
  });
}
