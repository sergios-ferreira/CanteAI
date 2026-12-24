import 'dart:convert';
import 'dart:io';

import 'package:canteai/db.dart';
import 'package:canteai/online.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('rodada escolhida pelo celular entra na ordem certa', () async {
    final folder = await Directory.systemTemp.createTemp('canteai');
    final server = await Process.start(Platform.isWindows ? 'python' : 'python3', [
      'server/canteai_server.py', '--porta', '0', '--host', '127.0.0.1', '--dados', folder.path,
    ]);
    addTearDown(() async {
      server.kill();
      await server.exitCode;
      await folder.delete(recursive: true);
    });
    final port = await server.stdout.transform(utf8.decoder).transform(const LineSplitter()).first;
    final online = Online(url: 'http://127.0.0.1:$port/canteai', key: 'a' * 32);

    await Db.open(path: inMemoryDatabasePath);
    addTearDown(Db.instance.close);
    final db = Db.instance;
    final videos = await db.videos();
    final ids = [for (final v in videos.take(4)) v['youtube_id'] as String];

    expect(await online.current(), isNull);
    await online.open(2);
    // Outro computador não manda na rodada.
    await expectLater(
        Online(url: online.url, key: 'b' * 32).close(), throwsA(isA<Exception>()));

    Future<Map<String, dynamic>> post(String action, Map<String, Object?> body) async =>
        jsonDecode((await http.post(Uri.parse('${online.url}/api/$action'),
                body: jsonEncode(body)))
            .body) as Map<String, dynamic>;
    final night = jsonDecode((await http.get(Uri.parse('${online.url}/api/noite'))).body)['noite'];
    for (final (name, songs) in [
      ('Ana', [ids[0], ids[1]]),
      ('Sérgio', [ids[2], ids[3]]),
    ]) {
      final me = await post('entrar', {'noite': night, 'nome': name});
      // Sem todas as músicas, não salva.
      final half = await post('salvar', {
        'noite': night,
        'pessoa': me['pessoa'],
        'senha': me['senha'],
        'musicas': {'1': songs[0]},
      });
      expect(half['erro'], isNotNull);
      expect((await online.current())!.allReady, isFalse);
      await post('salvar', {
        'noite': night,
        'pessoa': me['pessoa'],
        'senha': me['senha'],
        'musicas': {'1': songs[0], '2': songs[1]},
      });
    }
    expect((await online.current())!.allReady, isTrue);
    // Entrou e não terminou: fica de fora.
    await post('entrar', {'noite': night, 'nome': 'Marília'});
    final chosen = (await online.current())!;
    expect(chosen.allReady, isFalse);
    await online.close();
    expect(await online.current(), isNull);

    final session = (await db.session('multi'))['id'] as int;
    expect(await importNight(db, session, chosen), 4);
    final order = <String>[];
    var next = await db.nextTurn(session);
    while (next != null) {
      order.add('${next['round']} ${next['singer']}');
      await db.scoreQueued(next['queue_id'] as int, 50);
      next = await db.nextTurn(session);
    }
    expect(order, ['1 Ana', '1 Sérgio', '2 Ana', '2 Sérgio']);
  });
}
