import 'package:canteai/db.dart';
import 'package:canteai/movement.dart';
import 'package:canteai/search.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUp(() => Db.open(path: inMemoryDatabasePath));
  tearDown(() => Db.instance.close());

  Future<int> newVideo() async {
    final category = (await Db.instance.categories()).first['id'];
    await Db.instance.save('videos',
        {'category_id': category, 'title': 't', 'artist': 'a', 'youtube_id': 'abcdefghijk'});
    return (await Db.instance.videos()).last['id'] as int;
  }

  Future<int> join(int session, String name) async {
    await Db.instance.addSinger(session, name);
    return (await Db.instance.singers(session)).last['id'] as int;
  }

  Future<String> play(int session, int score) async {
    final turn = (await Db.instance.nextTurn(session))!;
    await Db.instance.scoreQueued(turn['queue_id'] as int, score);
    return '${turn['singer']} ${turn['round']}';
  }

  test('rodadas alternadas, quem chega depois e movimento no ranking', () async {
    final db = Db.instance;
    final video = await newVideo();
    final session = (await db.session('multi'))['id'] as int;
    await db.setTotalRounds(session, 2);
    final ana = await join(session, 'Ana');
    final bia = await join(session, 'Bia');
    for (final singer in [ana, bia]) {
      for (final round in await db.missingRounds(session, singer, 2)) {
        await db.pick(singer, video, round);
      }
      expect(await db.missingRounds(session, singer, 2), isEmpty);
    }

    expect(await play(session, 60), 'Ana 1');
    expect(await play(session, 70), 'Bia 1');
    expect(await db.currentRound(session), 2);

    final caio = await join(session, 'Caio');
    expect(await db.missingRounds(session, caio, 2), [2]);
    await db.pick(caio, video, 2);

    final before = await db.ranking(session);
    expect(await play(session, 90), 'Ana 2');
    final after = await db.ranking(session);
    expect(movement(before, after, ana), 1);
    expect(movement(before, after, bia), -1);
    expect(await play(session, 10), 'Bia 2');
    expect(await play(session, 99), 'Caio 2');
    expect(await db.nextTurn(session), isNull);
    expect(await db.currentRound(session), 3);
    expect((await db.ranking(session)).map((r) => r['name']), ['Caio', 'Ana', 'Bia']);
    expect(await db.ranking(session, maxRound: 1), hasLength(2));
  });

  test('sair apaga só a fila; voltar mantém as notas; resetar mantém os nomes', () async {
    final db = Db.instance;
    final video = await newVideo();
    final session = (await db.session('multi'))['id'] as int;
    final ana = await join(session, 'Ana');
    await db.pick(ana, video, 1);
    await db.pick(ana, video, 2);
    await play(session, 80);
    await db.removeSinger(ana);
    expect(await db.singers(session), isEmpty);
    expect(await db.plan(session), hasLength(1));
    await db.addSinger(session, ' ana ');
    expect((await db.singers(session)).single['id'], ana);
    expect(await db.ranking(session), hasLength(1));

    await db.resetScores(session);
    expect(await db.ranking(session), isEmpty);
    expect(await db.currentRound(session), 1);
    expect(await db.singers(session), hasLength(1));
  });

  test('fila do solo não se mistura com o grupo', () async {
    final db = Db.instance;
    final video = await newVideo();
    final solo = (await db.session('single'))['id'] as int;
    final multi = (await db.session('multi'))['id'] as int;
    await db.addSinger(solo, 'Ana');
    final ana = (await db.singers(solo)).single['id'] as int;
    await db.enqueue(ana, video);
    await db.enqueue(ana, video);
    expect(await db.ranking(solo), isEmpty);
    final queue = await db.queue(ana);
    await db.scoreQueued(queue.first['queue_id'] as int, 50);
    expect(await db.queue(ana), hasLength(1));
    expect(await db.ranking(solo), hasLength(1));
    expect(await db.ranking(multi), isEmpty);
  });

  test('single player: ranking e reset são só da própria pessoa', () async {
    final db = Db.instance;
    final video = await newVideo();
    final solo = (await db.session('single'))['id'] as int;
    await db.addSinger(solo, 'Ana');
    final ana = (await db.singers(solo)).single['id'] as int;
    await db.addSinger(solo, 'Bia');
    final bia = (await db.singers(solo)).last['id'] as int;
    await db.addScore(ana, video, 1, 40);
    await db.addScore(ana, video, 1, 90);
    await db.addScore(bia, video, 1, 70);

    expect((await db.songRanking(ana)).map((r) => r['score']), [90, 40]);
    await db.resetSinger(ana);
    expect(await db.songRanking(ana), isEmpty);
    expect(await db.songRanking(bia), hasLength(1));
  });

  test('Rock Nacional já vem com dez músicas', () async {
    final db = Db.instance;
    final rock = (await db.categories()).singleWhere((c) => c['name'] == 'Rock Nacional');
    final songs = (await db.videos()).where((v) => v['category_id'] == rock['id']);
    expect(songs, hasLength(10));
  });

  test('busca ignora acentos e maiúsculas', () {
    expect(matchesQuery('EVIDENCIAS', ['Evidências', 'Chitãozinho']), isTrue);
    expect(matchesQuery('xororo', ['Evidências', 'Xororó']), isTrue);
    expect(matchesQuery('natal', ['Evidências']), isFalse);
  });
}
