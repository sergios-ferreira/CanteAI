import 'package:canteai/db.dart';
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

  test('rodadas, quem chega depois e placar pela média', () async {
    final db = Db.instance;
    final video = await newVideo();
    final session = (await db.session('multi'))['id'] as int;
    await db.addSinger(session, 'Ana');
    await db.addSinger(session, 'Bia');

    var next = (await db.nextSinger(session, 1))!;
    expect(next['name'], 'Ana');
    await db.addScore(next['id'] as int, video, 1, 60);
    next = (await db.nextSinger(session, 1))!;
    expect(next['name'], 'Bia');
    await db.addScore(next['id'] as int, video, 1, 70);
    expect(await db.nextSinger(session, 1), isNull);

    await db.nextRound(session);
    expect((await db.session('multi'))['round'], 2);
    await db.addSinger(session, 'Caio');
    final caio = (await db.singers(session)).last['id'] as int;
    await db.addScore(caio, video, 2, 90);

    final ranking = await db.ranking(session);
    expect(ranking.map((r) => r['name']), ['Caio', 'Bia', 'Ana']);
    expect(ranking.first['songs'], 1);
  });

  test('sair e voltar mantém as notas; resetar zera tudo menos os nomes', () async {
    final db = Db.instance;
    final video = await newVideo();
    final session = (await db.session('multi'))['id'] as int;
    await db.addSinger(session, 'Ana');
    final ana = (await db.singers(session)).single['id'] as int;
    await db.addScore(ana, video, 1, 80);
    await db.removeSinger(ana);
    expect(await db.singers(session), isEmpty);
    await db.addSinger(session, ' ana ');
    expect((await db.singers(session)).single['id'], ana);
    expect(await db.ranking(session), hasLength(1));

    await db.nextRound(session);
    await db.resetScores(session);
    expect(await db.ranking(session), isEmpty);
    expect((await db.session('multi'))['round'], 1);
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

  test('busca ignora acentos e maiúsculas', () {
    expect(matchesQuery('EVIDENCIAS', ['Evidências', 'Chitãozinho']), isTrue);
    expect(matchesQuery('xororo', ['Evidências', 'Xororó']), isTrue);
    expect(matchesQuery('natal', ['Evidências']), isFalse);
  });
}
