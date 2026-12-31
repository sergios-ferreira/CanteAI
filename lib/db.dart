import 'dart:convert';
import 'dart:math';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'broken_links.dart';
import 'replaced_links.dart';
import 'score.dart';
import 'search.dart';
import 'seed_phrases.dart';
import 'seed_songs.dart';
import 'titles.dart';

typedef DbRow = Map<String, Object?>;

/// Banco local. Guarda só categorias, links (com título e artista) e frases.
class Db {
  Db._(this._db);

  final Database _db;
  static late Db instance;

  /// [path] permite usar outro banco (os testes usam um em memória).
  /// [repertoire] é o JSON das músicas que vêm com o app, linhas
  /// [categoria, título, artista, ID do vídeo].
  static Future<void> open({String? path, String? repertoire}) async {
    sqfliteFfiInit();
    path ??= p.join((await getApplicationSupportDirectory()).path, 'canteai.db');
    final db = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 23,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, version) async {
          await _create(db);
          await _createGame(db);
          await _addTotalRounds(db);
          await _addBroken(db);
          await _addSeedSongs(db);
          if (repertoire != null) await _addRepertoire(db, repertoire);
          await _flagBrokenLinks(db);
          await _addHistory(db);
          await _addSettings(db);
        },
        onUpgrade: (db, from, to) async {
          if (from < 2) await _createGame(db);
          if (from < 3) await _addTotalRounds(db);
          if (from < 4) {
            await _normalizeTitles(db);
            await _addSeedSongs(db);
          }
          // Links que saíram do ar em versões anteriores.
          if (from < 5) {
            await db.update('videos', {'youtube_id': 'pcupYEPKs8c'},
                where: "youtube_id IN ('920HGv3vVjM', 'lKxLxfyBhGE')");
          }
          if (from < 10) await _addBroken(db);
          // Antes de acrescentar o repertório, para a troca não virar música repetida.
          if (from < 15) await _replaceLinks(db);
          if (from < 11 && repertoire != null) await _addRepertoire(db, repertoire);
          if (from < 12) await _splitBregaCalypso(db);
          if (from < 13) await _createTecnobrega(db);
          if (from < 14) await _flagBrokenLinks(db);
          if (from < 20 && repertoire != null) await _addRepertoire(db, repertoire);
          if (from < 21) await _addHistory(db);
          if (from < 22) await _addSettings(db);
          if (from < 23 && repertoire != null) await _addRepertoire(db, repertoire);
        },
        singleInstance: path != inMemoryDatabasePath,
      ),
    );
    instance = Db._(db);
  }

  Future<void> close() => _db.close();

  static Future<void> _createGame(Database db) async {
    await db.execute('''
      CREATE TABLE sessions (
        id INTEGER PRIMARY KEY,
        mode TEXT NOT NULL UNIQUE CHECK (mode IN ('single', 'multi')),
        round INTEGER NOT NULL DEFAULT 1,
        started_at TEXT NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE singers (
        id INTEGER PRIMARY KEY,
        session_id INTEGER NOT NULL REFERENCES sessions(id) ON DELETE CASCADE,
        name TEXT NOT NULL,
        active INTEGER NOT NULL DEFAULT 1
      )''');
    await db.execute('''
      CREATE TABLE performances (
        id INTEGER PRIMARY KEY,
        singer_id INTEGER NOT NULL REFERENCES singers(id) ON DELETE CASCADE,
        video_id INTEGER REFERENCES videos(id) ON DELETE SET NULL,
        round INTEGER NOT NULL,
        score INTEGER CHECK (score BETWEEN 0 AND 100)
      )''');
  }

  /// Guarda quando cada nota saiu. O histórico é uma cópia à parte, que continua
  /// depois de zerar o placar, tirar um cantor ou apagar uma música.
  static Future<void> _addHistory(Database db) async {
    final columns = await db.rawQuery('PRAGMA table_info(performances)');
    if (!columns.any((c) => c['name'] == 'sung_at')) {
      await db.execute('ALTER TABLE performances ADD COLUMN sung_at TEXT');
    }
    await db.execute('''
      CREATE TABLE IF NOT EXISTS history (
        id INTEGER PRIMARY KEY,
        singer_id INTEGER NOT NULL,
        singer TEXT NOT NULL,
        title TEXT NOT NULL,
        artist TEXT NOT NULL,
        score INTEGER NOT NULL,
        mode TEXT NOT NULL,
        sung_at TEXT NOT NULL
      )''');
    const record = '''
        UPDATE performances SET sung_at = datetime('now', 'localtime') WHERE id = NEW.id;
        INSERT INTO history (singer_id, singer, title, artist, score, mode, sung_at)
        SELECT s.id, s.name, COALESCE(v.title, 'Música apagada'), COALESCE(v.artist, ''),
               NEW.score, g.mode, datetime('now', 'localtime')
        FROM singers s JOIN sessions g ON g.id = s.session_id
        LEFT JOIN videos v ON v.id = NEW.video_id
        WHERE s.id = NEW.singer_id;''';
    await db.execute('CREATE TRIGGER IF NOT EXISTS score_added AFTER INSERT ON performances '
        'WHEN NEW.score IS NOT NULL BEGIN $record END');
    await db.execute('CREATE TRIGGER IF NOT EXISTS score_given AFTER UPDATE OF score ON performances '
        'WHEN OLD.score IS NULL AND NEW.score IS NOT NULL BEGIN $record END');
  }

  static Future<void> _addSettings(Database db) =>
      db.execute('CREATE TABLE IF NOT EXISTS settings (name TEXT PRIMARY KEY, value TEXT NOT NULL)');

  Future<String?> setting(String name) async =>
      (await _db.query('settings', where: 'name = ?', whereArgs: [name]))
          .firstOrNull?['value'] as String?;

  Future<void> setSetting(String name, String value) async {
    await _db.insert('settings', {'name': name, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Todas as notas já dadas, da mais nova para a mais antiga.
  Future<List<DbRow>> history() => _db.query('history', orderBy: 'sung_at DESC, id DESC');

  /// Com Vários Cantores, rodadas = quantas músicas cada pessoa canta.
  static Future<void> _addTotalRounds(Database db) => db
      .execute('ALTER TABLE sessions ADD COLUMN total_rounds INTEGER NOT NULL DEFAULT 3');

  /// Marca de "link com problema", para corrigir depois em Gerenciar.
  static Future<void> _addBroken(Database db) =>
      db.execute('ALTER TABLE videos ADD COLUMN broken INTEGER NOT NULL DEFAULT 0');

  /// Troca o vídeo sem mexer no resto (fila e notas continuam na mesma música).
  static Future<void> _replaceLinks(Database db) async {
    final batch = db.batch();
    replacedLinks.forEach((old, id) => batch.rawUpdate(
        'UPDATE videos SET youtube_id = ?, broken = 0 WHERE youtube_id = ? '
        'AND NOT EXISTS (SELECT 1 FROM videos WHERE youtube_id = ?)',
        [id, old, id]));
    await batch.commit(noResult: true);
  }

  static Future<void> _flagBrokenLinks(Database db) => db.update('videos', {'broken': 1},
      where: 'youtube_id IN (${List.filled(brokenLinks.length, '?').join(', ')})',
      whereArgs: brokenLinks);

  Future<void> setBroken(int videoId, bool broken) => _db
      .update('videos', {'broken': broken ? 1 : 0}, where: 'id = ?', whereArgs: [videoId]);

  /// Aplica o padrão nas músicas cadastradas antes dele.
  static Future<void> _normalizeTitles(Database db) async {
    for (final v in await db.query('videos')) {
      await db.update(
          'videos',
          {
            'title': cleanTitle(v['title'] as String),
            'artist': cleanTitle(v['artist'] as String),
          },
          where: 'id = ?',
          whereArgs: [v['id']]);
    }
  }

  /// Entra uma vez só: se a pessoa apagar as músicas, elas não voltam.
  /// Links que já foram cadastrados não são repetidos.
  static Future<void> _addSeedSongs(Database db) async {
    final found = await db.query('categories',
        where: 'lower(name) = ?', whereArgs: [seedCategory.toLowerCase()]);
    final category = found.isNotEmpty
        ? found.first['id'] as int
        : await db.insert('categories', {'name': seedCategory});
    for (final song in seedSongs) {
      final same = await db.query('videos', where: 'youtube_id = ?', whereArgs: [song.id]);
      if (same.isNotEmpty) continue;
      await db.insert('videos', {
        'category_id': category,
        'title': song.title,
        'artist': song.artist,
        'youtube_id': song.id,
      });
    }
  }

  /// Música igual é título e artista iguais, sem ligar para acento ou pontuação.
  static String _songKey(String title, String artist) =>
      normalize('$title|$artist').replaceAll(RegExp(r'[^a-z0-9|]'), '');

  /// A música já cadastrada com o mesmo vídeo ou o mesmo título e artista, se houver.
  Future<DbRow?> duplicate(
      {required String youtubeId, required String title, required String artist, int? id}) async {
    final key = _songKey(title, artist);
    return (await videos())
        .where((v) =>
            v['id'] != id &&
            (v['youtube_id'] == youtubeId ||
                _songKey(v['title'] as String, v['artist'] as String) == key))
        .firstOrNull;
  }

  /// A antiga categoria "Brega e Calypso" vira duas.
  static Future<void> _splitBregaCalypso(Database db) async {
    final old = await db.query('categories', where: "name = 'Brega e Calypso'");
    if (old.isEmpty) return;
    Future<int> category(String name) async {
      final found = await db.query('categories', where: 'name = ?', whereArgs: [name]);
      return found.isNotEmpty
          ? found.first['id'] as int
          : await db.insert('categories', {'name': name});
    }

    final from = old.first['id'];
    await db.update('videos', {'category_id': await category('Calypso')},
        where: "category_id = ? AND artist IN "
            "('BANDA CALYPSO', 'COMPANHIA DO CALYPSO', 'JOELMA', 'MUSA DO CALYPSO')",
        whereArgs: [from]);
    await db.update('videos', {'category_id': await category('Brega')},
        where: 'category_id = ?', whereArgs: [from]);
    await db.delete('categories', where: 'id = ?', whereArgs: [from]);
  }

  /// Os artistas do tecnobrega e do melody saem de "Brega".
  static Future<void> _createTecnobrega(Database db) async {
    const artists = [
      'BANDA AR 15',
      'BANDA BATIDÃO',
      'BANDA BATIDÃO DO MELODY',
      'BANDA LABAREDAS',
      'BANDA RAVELLY E BONDE DO BATIDÃO',
      'BANDA SAYONARA',
      'BANDA WARILOU',
      'GABY AMARANTOS',
      'NELSINHO RODRIGUES',
      'TECNO SHOW',
      'TEDDY MAX',
      'WANDERLEY ANDRADE',
    ];
    final brega = await db.query('categories', where: "name = 'Brega'");
    if (brega.isEmpty) return;
    final found = await db.query('categories', where: "name = 'Tecnobrega'");
    final id = found.isNotEmpty
        ? found.first['id'] as int
        : await db.insert('categories', {'name': 'Tecnobrega'});
    await db.update('videos', {'category_id': id},
        where: 'category_id = ? AND artist IN (${List.filled(artists.length, '?').join(', ')})',
        whereArgs: [brega.first['id'], ...artists]);
  }

  /// Entra uma vez só, sem repetir vídeo nem música, em nenhuma categoria.
  static Future<void> _addRepertoire(Database db, String json) async {
    final categories = {
      for (final c in await db.query('categories'))
        (c['name'] as String).toLowerCase(): c['id'] as int
    };
    final ids = <String>{};
    final songs = <String>{};
    for (final v in await db.query('videos')) {
      ids.add(v['youtube_id'] as String);
      songs.add(_songKey(v['title'] as String, v['artist'] as String));
    }
    // Embaralha (sempre igual) para "Recém adicionadas" não vir de uma categoria só.
    final rows = (jsonDecode(json) as List).cast<List<dynamic>>()..shuffle(Random(2026));
    final batch = db.batch();
    for (final row in rows) {
      final [name as String, title as String, artist as String, id as String] = row;
      final category = categories[name.toLowerCase()] ??=
          await db.insert('categories', {'name': name});
      if (!ids.add(id) || !songs.add(_songKey(title, artist))) continue;
      batch.insert('videos',
          {'category_id': category, 'title': title, 'artist': artist, 'youtube_id': id});
    }
    await batch.commit(noResult: true);
  }

  // --- Jogo: uma noite por modo ('single' ou 'multi') ---

  Future<DbRow> session(String mode) async {
    final found = await _db.query('sessions', where: 'mode = ?', whereArgs: [mode]);
    if (found.isNotEmpty) return found.first;
    await _db.insert('sessions', {'mode': mode, 'started_at': DateTime.now().toIso8601String()});
    return session(mode);
  }

  /// Quem está participando, na ordem em que entrou.
  Future<List<DbRow>> singers(int sessionId) => _db.query('singers',
      where: 'session_id = ? AND active = 1', whereArgs: [sessionId], orderBy: 'id');

  /// Inclui o cantor; se o nome já existiu na noite, reativa e mantém as notas.
  Future<void> addSinger(int sessionId, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final all = await _db.query('singers', where: 'session_id = ?', whereArgs: [sessionId]);
    for (final s in all) {
      if ((s['name'] as String).toLowerCase() == trimmed.toLowerCase()) {
        await _db.update('singers', {'active': 1}, where: 'id = ?', whereArgs: [s['id']]);
        return;
      }
    }
    await _db.insert('singers', {'session_id': sessionId, 'name': trimmed});
  }

  Future<void> removeSinger(int singerId) async {
    // A fila pendente sai junto; as notas já dadas ficam no placar.
    await _db.delete('performances', where: 'singer_id = ? AND score IS NULL', whereArgs: [singerId]);
    await _db.update('singers', {'active': 0}, where: 'id = ?', whereArgs: [singerId]);
  }

  // --- Único Cantor ---

  /// Nome de quem canta antes de se identificar no Placar.
  static const unnamedSinger = 'Cantor';

  /// Ao abrir o app o Único Cantor começa sem ninguém. A fila e as notas ficam
  /// guardadas e voltam quando a pessoa digitar o nome de novo.
  Future<void> forgetSoloSinger() async {
    final id = (await session('single'))['id'] as int;
    await _db.update('singers', {'active': 0},
        where: 'session_id = ? AND name <> ?', whereArgs: [id, unnamedSinger]);
  }

  /// Nota de uma música cantada fora do Placar (Início, busca ou fila): entra no
  /// ranking de Único Cantor, no nome de quem estiver lá.
  Future<void> addSoloScore(int videoId, int score, [String? name]) async {
    final id = (await session('single'))['id'] as int;
    if (name != null) {
      await setSoloSinger(name);
    } else if ((await singers(id)).isEmpty) {
      await addSinger(id, unnamedSinger);
    }
    await addScore((await singers(id)).last['id'] as int, videoId, 1, score);
  }

  /// Passa a vez no Único Cantor para [name]: a fila pendente vai junto e as notas
  /// de cada um continuam guardadas no próprio nome.
  Future<void> setSoloSinger(String name) async {
    final id = (await session('single'))['id'] as int;
    final wanted = name.trim().toLowerCase();
    if (wanted.isEmpty) return;
    await claimSoloScores(id, name);
    await addSinger(id, name);
    final active = await singers(id);
    final owner = active.firstWhere((s) => (s['name'] as String).toLowerCase() == wanted)['id'] as int;
    for (final s in active) {
      if (s['id'] == owner) continue;
      await _db.update('performances', {'singer_id': owner},
          where: 'singer_id = ? AND score IS NULL', whereArgs: [s['id']]);
      await removeSinger(s['id'] as int);
    }
  }

  /// Nomes de quem já cantou, do mais recente para o mais antigo.
  Future<List<String>> recentSingers([int limit = 8]) async => [
        for (final row in await _db.rawQuery(
            'SELECT singer FROM history WHERE singer <> ? '
            'GROUP BY singer ORDER BY MAX(id) DESC LIMIT ?',
            [unnamedSinger, limit]))
          row['singer'] as String
      ];

  /// Quem se identifica depois leva as notas que estavam sem nome.
  Future<void> claimSoloScores(int sessionId, String name) async {
    final unnamed = (await singers(sessionId))
        .where((s) => s['name'] == unnamedSinger)
        .firstOrNull?['id'] as int?;
    final wanted = name.trim().toLowerCase();
    if (unnamed == null || wanted.isEmpty || wanted == unnamedSinger.toLowerCase()) return;
    await addSinger(sessionId, name);
    final owner = (await singers(sessionId))
        .firstWhere((s) => (s['name'] as String).toLowerCase() == wanted)['id'] as int;
    await _db.update('history', {'singer_id': owner, 'singer': name.trim()},
        where: 'singer_id = ?', whereArgs: [unnamed]);
    await _db.update('performances', {'singer_id': owner},
        where: 'singer_id = ?', whereArgs: [unnamed]);
    await _db.delete('singers', where: 'id = ?', whereArgs: [unnamed]);
  }

  // --- Vários Cantores ---

  Future<void> setTotalRounds(int sessionId, int total) async {
    await _db.update('sessions', {'total_rounds': total}, where: 'id = ?', whereArgs: [sessionId]);
    await _db.delete('performances',
        where: 'score IS NULL AND round > ? AND '
            'singer_id IN (SELECT id FROM singers WHERE session_id = ?)',
        whereArgs: [total, sessionId]);
  }

  /// A menor rodada com música pendente; sem pendências, a seguinte à última cantada.
  Future<int> currentRound(int sessionId) async {
    final row = (await _db.rawQuery('''
      SELECT MIN(CASE WHEN p.score IS NULL AND s.active = 1 THEN p.round END) AS pending,
             MAX(CASE WHEN p.score IS NOT NULL THEN p.round END) AS done
      FROM performances p JOIN singers s ON s.id = p.singer_id
      WHERE s.session_id = ?''', [sessionId]))
        .first;
    return row['pending'] as int? ?? ((row['done'] as int? ?? 0) + 1);
  }

  /// Tudo que foi escolhido ou cantado na noite.
  Future<List<DbRow>> plan(int sessionId) => _db.rawQuery('''
      SELECT p.id, p.singer_id, p.round, p.score, p.video_id, v.title
      FROM performances p JOIN singers s ON s.id = p.singer_id
      LEFT JOIN videos v ON v.id = p.video_id
      WHERE s.session_id = ? ORDER BY p.round, p.singer_id''', [sessionId]);

  /// Rodadas, da atual até a última, em que a pessoa ainda não escolheu música.
  Future<List<int>> missingRounds(int sessionId, int singerId, int total) async {
    final current = await currentRound(sessionId);
    final taken = await _db.query('performances',
        columns: ['round'],
        where: 'singer_id = ? AND (score IS NOT NULL OR video_id IS NOT NULL)',
        whereArgs: [singerId]);
    final rounds = taken.map((r) => r['round']).toSet();
    return [
      for (var r = current; r <= total; r++)
        if (!rounds.contains(r)) r
    ];
  }

  Future<void> pick(int singerId, int videoId, int round) async {
    await _db.insert('performances', {'singer_id': singerId, 'video_id': videoId, 'round': round});
  }

  /// Troca a escolha daquela rodada, se ela ainda não foi cantada.
  Future<bool> replacePick(int singerId, int videoId, int round) async {
    final found = await _db.query('performances',
        where: 'singer_id = ? AND round = ?', whereArgs: [singerId, round]);
    if (found.any((p) => p['score'] != null)) return false;
    await _db.delete('performances',
        where: 'singer_id = ? AND round = ?', whereArgs: [singerId, round]);
    await pick(singerId, videoId, round);
    return true;
  }

  /// Próxima apresentação: rodada por rodada, na ordem de entrada das pessoas.
  Future<DbRow?> nextTurn(int sessionId) async {
    final rows = await _db.rawQuery('''
      SELECT v.*, p.id AS queue_id, p.round, s.id AS singer_id, s.name AS singer
      FROM performances p
      JOIN singers s ON s.id = p.singer_id
      JOIN videos v ON v.id = p.video_id
      WHERE s.session_id = ? AND s.active = 1 AND p.score IS NULL
      ORDER BY p.round, s.id LIMIT 1''', [sessionId]);
    return rows.firstOrNull;
  }

  Future<void> addScore(int singerId, int videoId, int round, int score) async {
    await _db.insert('performances',
        {'singer_id': singerId, 'video_id': videoId, 'round': round, 'score': score});
  }

  /// Coloca uma música na fila do modo solo (nota vazia até ser cantada).
  Future<void> enqueue(int singerId, int videoId) async {
    await _db.insert('performances', {'singer_id': singerId, 'video_id': videoId, 'round': 1});
  }

  /// Fila pendente, com os dados do vídeo e o id do item em `queue_id`.
  Future<List<DbRow>> queue(int singerId) => _db.rawQuery('''
      SELECT v.*, p.id AS queue_id FROM performances p
      JOIN videos v ON v.id = p.video_id
      WHERE p.singer_id = ? AND p.score IS NULL ORDER BY p.id''', [singerId]);

  Future<void> scoreQueued(int queueId, int score) async {
    await _db.update('performances', {'score': score}, where: 'id = ?', whereArgs: [queueId]);
  }

  /// Placar pela média, para não prejudicar quem chegou depois.
  /// [maxRound] devolve o placar como estava ao fim daquela rodada.
  Future<List<DbRow>> ranking(int sessionId, {int? maxRound}) => _db.rawQuery('''
      SELECT s.id, s.name, AVG(p.score) AS average, COUNT(p.score) AS songs
      FROM singers s JOIN performances p ON p.singer_id = s.id
      WHERE s.session_id = ? AND p.score IS NOT NULL AND p.round <= ?
      GROUP BY s.id ORDER BY average DESC, songs DESC, s.name''', [sessionId, maxRound ?? 1000]);

  /// Ranking do Único Cantor: as músicas da própria pessoa, da maior nota para a menor.
  Future<List<DbRow>> songRanking(int singerId) => _db.rawQuery('''
      SELECT COALESCE(v.title, 'Música apagada') AS title, p.score, p.sung_at
      FROM performances p LEFT JOIN videos v ON v.id = p.video_id
      WHERE p.singer_id = ? AND p.score IS NOT NULL
      ORDER BY p.score DESC, p.id''', [singerId]);

  /// Zera as notas e a fila de uma pessoa só.
  Future<void> resetSinger(int singerId) async {
    await _db.delete('performances', where: 'singer_id = ?', whereArgs: [singerId]);
  }

  /// Zera notas e escolhas. Os participantes continuam.
  Future<void> resetScores(int sessionId) async {
    await _db.transaction((txn) async {
      await txn.delete('performances',
          where: 'singer_id IN (SELECT id FROM singers WHERE session_id = ?)',
          whereArgs: [sessionId]);
    });
  }

  static Future<void> _create(Database db) async {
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

  /// Inclui uma música escolhida no YouTube, criando a categoria se não houver.
  Future<int> addSong(String category, String title, String artist, String youtubeId) async {
    final found = (await categories())
        .where((c) => (c['name'] as String).toLowerCase() == category.toLowerCase())
        .firstOrNull;
    final categoryId =
        found?['id'] as int? ?? await _db.insert('categories', {'name': category});
    return _db.insert('videos', {
      'category_id': categoryId,
      'title': title.toUpperCase(),
      'artist': artist.toUpperCase(),
      'youtube_id': youtubeId,
    });
  }

  Future<List<DbRow>> categories() => _db.query('categories', orderBy: 'name');
  /// Com [playable], ficam de fora as marcadas com problema (só o Gerenciar as mostra).
  Future<List<DbRow>> videos({bool playable = false}) =>
      _db.query('videos', where: playable ? 'broken = 0' : null, orderBy: 'title');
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
