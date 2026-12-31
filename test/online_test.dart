import 'dart:convert';
import 'dart:io';

import 'package:canteai/db.dart';
import 'package:canteai/machine.dart';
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
    final pc = 'd' * 64;
    readMachine = () async => pc;
    // A contagem da demonstração fica no servidor, por máquina.
    final free = 'c' * 64;
    expect(await online.demoLeft(free), 5);
    for (var i = 0; i < 6; i++) {
      await online.demoLeft(free, use: true);
    }
    expect(await online.demoLeft(free), 0);
    expect(await online.demoLeft('f' * 64), 5);
    // Sem chave é demonstração: só uma pessoa na rodada.
    await online.open(5);
    expect((await online.current())!.rounds, 3);
    final demo = jsonDecode((await http.get(Uri.parse('${online.url}/api/noite'))).body)['noite'];
    Future<int> enter(String name) async => (await http.post(Uri.parse('${online.url}/api/entrar'),
            body: jsonEncode({'noite': demo, 'nome': name})))
        .statusCode;
    expect(await enter('Ana'), 200);
    expect(await enter('Bia'), 402);
    final made = await Process.run(Platform.isWindows ? 'python' : 'python3',
        ['server/canteai_server.py', '--dados', folder.path, '--chave', 'Teste']);
    final key = RegExp(r'VIP-\w{4}-\w{4}').firstMatch(made.stdout as String)![0]!;
    await expectLater(online.activate('Teste', 'VIP-0000-0000', pc), throwsA(isA<Refusal>()));
    await online.activate('Teste', key, pc);
    // A chave fica presa ao primeiro computador.
    await expectLater(
        Online(url: online.url, key: 'b' * 32).activate('Outro', key, 'e' * 64), throwsA(isA<Refusal>()));
    expect(await online.authorized(pc), isTrue);
    // A pasta copiada leva a chave do computador, mas não a máquina.
    expect(await online.authorized('e' * 64), isFalse);
    await Process.run(Platform.isWindows ? 'python' : 'python3',
        ['server/canteai_server.py', '--dados', folder.path, '--liberar', 'Teste']);
    expect(await online.authorized(pc), isFalse);
    await online.activate('Teste', key, pc);
    await online.open(2);
    // Outro computador não manda na rodada: o dele é outro.
    await Online(url: online.url, key: 'b' * 32).close();
    expect(await online.current(), isNotNull);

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

  test('música do YouTube entra no catálogo com categoria nova', () async {
    await Db.open(path: inMemoryDatabasePath);
    addTearDown(Db.instance.close);
    final db = Db.instance;
    final session = (await db.session('multi'))['id'] as int;
    final night = OnlineNight('abcd1234', 1, [
      OnlinePerson('Ana', true, {1: 'novaMusica1'},
          fresh: {'novaMusica1': NewSong('Canção Nova', 'Fulano', 'Categoria Inédita')}),
    ]);
    final added = <List<String>>[];
    expect(await importNight(db, session, night, added: added.add), 1);
    expect(added, [
      ['Categoria Inédita', 'CANÇÃO NOVA', 'FULANO', 'novaMusica1']
    ]);
    expect((await db.categories()).map((c) => c['name']), contains('Categoria Inédita'));
    final turn = (await db.nextTurn(session))!;
    expect(turn['title'], 'CANÇÃO NOVA');
  });

  test('servidor busca no YouTube, organiza e bloqueia o que não toca', () async {
    final python = Platform.isWindows ? 'python' : 'python3';
    final folder = await Directory.systemTemp.createTemp('canteai');
    Future<(Process, String)> start(List<String> args, [Map<String, String>? env]) async {
      final process = await Process.start(python, args, environment: env);
      addTearDown(() async {
        process.kill();
        await process.exitCode;
      });
      return (
        process,
        await process.stdout.transform(utf8.decoder).transform(const LineSplitter()).first
      );
    }

    addTearDown(() => folder.delete(recursive: true));
    final (_, fake) = await start(['test/fake_apis.py']);
    final (_, port) = await start([
      'server/canteai_server.py', '--porta', '0', '--host', '127.0.0.1', '--dados', folder.path,
    ], {
      'YOUTUBE_API_KEY': 'x',
      'NVIDIA_API_KEY': 'x',
      'CANTEAI_YOUTUBE_API': 'http://127.0.0.1:$fake',
      'CANTEAI_NVIDIA_API': 'http://127.0.0.1:$fake',
      'PYTHONUTF8': '1',
    });
    final online = Online(url: 'http://127.0.0.1:$port/canteai', key: 'a' * 32);
    Future<Map<String, dynamic>> post(String action, Map<String, Object?> body) async =>
        jsonDecode(utf8.decode((await http.post(Uri.parse('${online.url}/api/$action'),
                body: jsonEncode(body)))
            .bodyBytes)) as Map<String, dynamic>;

    final night = (await online.open(1, ['Forró']))!;
    final me = await post('entrar', {'noite': night.id, 'nome': 'Ana'});
    final who = {'noite': night.id, 'pessoa': me['pessoa'], 'senha': me['senha']};
    final found = await post('buscar', {...who, 'q': 'canção nova'});
    // Só os que se dizem karaokê e deixam tocar fora do YouTube.
    expect([for (final v in found['videos'] as List) v['v']], ['novaMusica1', 'ruimDeTocar']);
    await post('salvar', {...who, 'musicas': {'1': 'novaMusica1'}});

    var song = (await online.current())!.people.single.fresh['novaMusica1']!;
    for (var i = 0; i < 50 && song.ai == 'pendente'; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      song = (await online.current())!.people.single.fresh['novaMusica1']!;
    }
    expect((song.ai, song.title, song.category), ('ok', 'Canção Nova', 'Forró'));

    // Outro computador tem a própria rodada e não mexe nesta.
    final other = Online(url: online.url, key: 'b' * 32);
    final second = (await other.open(2))!;
    expect(second.id, isNot(night.id));
    expect((await online.current())!.id, night.id);
    expect((await other.current())!.id, second.id);
    expect(online.roundUrl(night), endsWith('?r=${night.id}'));
    Future<Object?> seen(String query) async => (jsonDecode(utf8
            .decode((await http.get(Uri.parse('${online.url}/api/noite$query'))).bodyBytes))
        as Map)['noite'];
    expect(await seen('?r=${night.id}'), night.id);
    expect(await seen('?r=${second.id}'), second.id);
    await other.reject(['novaMusica1']);
    expect((await online.current())!.people.single.ready, isTrue);
    await other.close();

    final after = (await online.reject(['novaMusica1']))!;
    expect(after.people.single.ready, isFalse);
    expect(after.people.single.refused, hasLength(1));
    expect((await post('salvar', {...who, 'musicas': {'1': 'novaMusica1'}}))['erro'], isNotNull);
  });
}
