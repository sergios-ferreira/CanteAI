import 'package:canteai/db.dart';
import 'package:canteai/license.dart';
import 'package:canteai/machine.dart';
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

    var here = 'a' * 64;
    readMachine = () async => here;
    await saveLicense('Sérgio', here);
    expect(await canSing(day), isTrue);
  });

  test('a licença só vale na máquina em que foi ativada', () async {
    await Db.open(path: inMemoryDatabasePath);
    addTearDown(Db.instance.close);
    var here = 'a' * 64;
    bool? server = true;
    readMachine = () async => here;
    askServer = (_) async => server;
    await saveLicense('Bruno', here);

    expect(await authorized(), isTrue);
    server = null; // sem internet
    expect(await authorized(), isTrue);
    server = false; // chave liberada
    expect(await authorized(), isFalse);
    server = null; // desligar a internet não destrava
    expect(await authorized(), isFalse);
    server = true;
    expect(await authorized(), isTrue);

    here = 'b' * 64; // pasta copiada para outro computador
    server = null;
    expect(await authorized(), isFalse);
    expect(await isVip(), isFalse);
  });
}
