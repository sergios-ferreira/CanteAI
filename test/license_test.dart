import 'package:canteai/db.dart';
import 'package:canteai/license.dart';
import 'package:canteai/machine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('demonstração: limite por dia, só com internet; com chave, sem limite', () async {
    await Db.open(path: inMemoryDatabasePath);
    addTearDown(Db.instance.close);
    final day = DateTime(2026, 12, 31, 20);
    var here = 'a' * 64;
    int? server = demoSongsPerDay;
    var sent = 0;
    readMachine = () async => here;
    askDemo = (_, use) async {
      if (use) sent++;
      return server;
    };

    server = null; // sem internet
    expect(await demoBlock(day), contains('internet'));
    server = 0; // reinstalou: o banco local zerou, o da VPS não
    expect(await demoBlock(day), contains('já foram cantadas'));
    server = demoSongsPerDay;
    for (var i = 0; i < demoSongsPerDay; i++) {
      expect(await demoBlock(day), isNull);
      await countSong(day);
    }
    expect(sent, demoSongsPerDay);
    expect(await demoBlock(day), isNotNull);
    // Voltar o relógio não libera; o dia seguinte sim.
    expect(await demoBlock(DateTime(2026, 12, 30)), isNotNull);
    expect(await demoBlock(DateTime(2027, 1, 1)), isNull);

    await saveLicense('Sérgio', here);
    server = null; // VIP canta mesmo sem resposta da VPS
    expect(await demoBlock(day), isNull);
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
