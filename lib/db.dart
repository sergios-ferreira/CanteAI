import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'score.dart';
import 'seed_phrases.dart';

typedef DbRow = Map<String, Object?>;

/// Banco local. Guarda só categorias, links (com título e artista) e frases.
class Db {
  Db._(this._db);

  final Database _db;
  static late final Db instance;

  /// [path] permite usar outro banco (os testes usam um em memória).
  static Future<void> open({String? path}) async {
    sqfliteFfiInit();
    final dir = await getApplicationSupportDirectory();
    final db = await databaseFactoryFfi.openDatabase(
      path ?? p.join(dir.path, 'canteai.db'),
      options: OpenDatabaseOptions(
        version: 1,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: _create,
      ),
    );
    instance = Db._(db);
  }

  static Future<void> _create(Database db, int version) async {
    await db.execute('CREATE TABLE categories (id INTEGER PRIMARY KEY, name TEXT NOT NULL)');
    await db.execute('''
      CREATE TABLE videos (
        id INTEGER PRIMARY KEY,
        category_id INTEGER NOT NULL REFERENCES categories(id) ON DELETE CASCADE,
        title TEXT NOT NULL,
        artist TEXT NOT NULL,
        youtube_id TEXT NOT NULL
      )''');
    await db.execute(
        'CREATE TABLE phrases (id INTEGER PRIMARY KEY, band TEXT NOT NULL, text TEXT NOT NULL)');
    for (final name in ['Sertanejo', 'Infantil', 'Festa de Fim de Ano']) {
      await db.insert('categories', {'name': name});
    }
    for (final entry in seedPhrases.entries) {
      for (final text in entry.value) {
        await db.insert('phrases', {'band': entry.key, 'text': text});
      }
    }
  }

  Future<List<DbRow>> categories() => _db.query('categories', orderBy: 'name');
  Future<List<DbRow>> videos() => _db.query('videos', orderBy: 'title');
  Future<List<DbRow>> phrases(Band band) =>
      _db.query('phrases', where: 'band = ?', whereArgs: [band.name], orderBy: 'id');

  /// Insere quando id é null; caso contrário, atualiza.
  Future<void> save(String table, DbRow values, [int? id]) async {
    if (id == null) {
      await _db.insert(table, values);
    } else {
      await _db.update(table, values, where: 'id = ?', whereArgs: [id]);
    }
  }

  Future<void> delete(String table, int id) async {
    await _db.delete(table, where: 'id = ?', whereArgs: [id]);
  }
}
