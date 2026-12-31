import 'package:canteai/db.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('música cantada fora do Placar entra no ranking de Único Cantor', () async {
    await Db.open(path: inMemoryDatabasePath);
    addTearDown(Db.instance.close);
    final db = Db.instance;
    final videos = await db.videos();
    final session = (await db.session('single'))['id'] as int;

    await db.addSoloScore(videos[0]['id'] as int, 70);
    await db.addSoloScore(videos[1]['id'] as int, 90);
    var singer = (await db.singers(session)).single;
    expect(singer['name'], Db.unnamedSinger);
    expect([for (final s in await db.songRanking(singer['id'] as int)) s['score']], [90, 70]);

    expect((await db.songRanking(singer['id'] as int)).first['sung_at'], isNotNull);

    // Ao digitar o nome, as notas vão junto, e as próximas entram nele.
    await db.claimSoloScores(session, 'Sérgio');
    await db.addSoloScore(videos[2]['id'] as int, 50);
    singer = (await db.singers(session)).single;
    expect(singer['name'], 'Sérgio');
    expect(await db.songRanking(singer['id'] as int), hasLength(3));

    // O histórico guarda a data, leva o nome e continua depois de zerar.
    await db.resetSinger(singer['id'] as int);
    final history = await db.history();
    expect([for (final h in history) h['score']], [50, 90, 70]);
    expect({for (final h in history) h['singer']}, {'Sérgio'});
    expect(history.first['sung_at'], matches(RegExp(r'^\d{4}-\d{2}-\d{2} \d{2}:\d{2}')));

    // Outra pessoa canta: a fila vai com ela e as notas de cada um ficam separadas.
    await db.enqueue(singer['id'] as int, videos[0]['id'] as int);
    await db.addSoloScore(videos[1]['id'] as int, 80, 'Bruno');
    final bruno = (await db.singers(session)).single;
    expect(bruno['name'], 'Bruno');
    expect(await db.queue(bruno['id'] as int), hasLength(1));
    expect(await db.songRanking(bruno['id'] as int), hasLength(1));
    expect(await db.recentSingers(), ['Bruno', 'Sérgio']);
  });

  test('ao abrir o app o nome some, e a fila volta quando a pessoa retorna', () async {
    await Db.open(path: inMemoryDatabasePath);
    addTearDown(Db.instance.close);
    final db = Db.instance;
    final video = (await db.videos()).first['id'] as int;
    final session = (await db.session('single'))['id'] as int;
    await db.setSoloSinger('Sérgio');
    await db.enqueue((await db.singers(session)).single['id'] as int, video);

    await db.forgetSoloSinger();
    expect(await db.singers(session), isEmpty);

    await db.setSoloSinger('Sérgio');
    final singer = (await db.singers(session)).single;
    expect(await db.queue(singer['id'] as int), hasLength(1));
  });
}
