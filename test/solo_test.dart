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

    // Ao digitar o nome, as notas vão junto, e as próximas entram nele.
    await db.claimSoloScores(session, 'Sérgio');
    await db.addSoloScore(videos[2]['id'] as int, 50);
    singer = (await db.singers(session)).single;
    expect(singer['name'], 'Sérgio');
    expect(await db.songRanking(singer['id'] as int), hasLength(3));
  });
}
