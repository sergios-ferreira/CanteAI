import 'dart:io';

import 'package:canteai/db.dart';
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
    await Db.instance.close();
  });
}
