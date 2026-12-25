import 'dart:io';

import 'package:canteai/db.dart';
import 'package:canteai/replaced_links.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('repertório entra sem repetir vídeo', () async {
    final json = File('assets/musicas/repertorio.json').readAsStringSync();
    await Db.open(path: inMemoryDatabasePath, repertoire: json);
    final videos = await Db.instance.videos();
    final ids = videos.map((v) => v['youtube_id']).toSet();

    expect(ids, hasLength(videos.length));
    expect(videos.length, greaterThan(1400));
    // Os links que não tocam ficam marcados e fora das telas de escolha.
    final playable = await Db.instance.videos(playable: true);
    expect(videos.length - playable.length, lessThan(20));
    await Db.instance.close();
  });

  test('atualiza o banco antigo e separa Brega, Calypso e Tecnobrega', () async {
    final json = File('assets/musicas/repertorio.json').readAsStringSync();
    final dir = Directory.systemTemp.createTempSync('canteai');
    final path = '${dir.path}/antigo.db';

    // Um banco como o de antes: categoria junta e sem o repertório novo.
    await Db.open(path: path);
    await Db.instance.save('categories', {'name': 'Brega e Calypso'});
    final old = (await Db.instance.categories())
        .firstWhere((c) => c['name'] == 'Brega e Calypso')['id'];
    var n = 0;
    for (final artist in ['JOELMA', 'GABY AMARANTOS', 'REGINALDO ROSSI']) {
      await Db.instance.save('videos', {
        'category_id': old,
        'title': 'TESTE $artist',
        'artist': artist,
        'youtube_id': 'antigo0000${n++}',
      });
    }
    await Db.instance.save('videos', {
      'category_id': old,
      'title': 'LINK RUIM',
      'artist': 'X',
      'youtube_id': replacedLinks.keys.first,
    });
    await Db.instance.close();
    final raw = await databaseFactoryFfi.openDatabase(path);
    await raw.execute('PRAGMA user_version = 10');
    await raw.close();

    await Db.open(path: path, repertoire: json);
    final names = {
      for (final c in await Db.instance.categories()) c['id']: c['name'] as String
    };
    final videos = await Db.instance.videos();
    String of(String title) =>
        names[videos.firstWhere((v) => v['title'] == title)['category_id']]!;

    expect(names.values, isNot(contains('Brega e Calypso')));
    expect(of('TESTE JOELMA'), 'Calypso');
    expect(of('TESTE GABY AMARANTOS'), 'Tecnobrega');
    expect(of('TESTE REGINALDO ROSSI'), 'Brega');
    expect(videos.length, greaterThan(1800));
    // O link ruim foi trocado no banco antigo, sem duplicar a música.
    final ids = videos.map((v) => v['youtube_id']).toSet();
    expect(ids, contains(replacedLinks.values.first));
    expect(ids, isNot(contains(replacedLinks.keys.first)));
    expect(ids, hasLength(videos.length));
    await Db.instance.close();
    dir.deleteSync(recursive: true);
  });
}
