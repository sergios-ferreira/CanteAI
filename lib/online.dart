import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'db.dart';
import 'screens/song_list.dart';

/// Quem entrou pelo celular. [songs] é rodada (a partir de 1) → ID do vídeo.
class OnlinePerson {
  OnlinePerson(this.name, this.ready, this.songs);
  final String name;
  final bool ready;
  final Map<int, String> songs;
}

/// A rodada aberta para escolha pelo celular.
class OnlineNight {
  OnlineNight(this.id, this.rounds, this.people);
  final String id;
  final int rounds;
  final List<OnlinePerson> people;

  /// O código curto que aparece no app e no celular.
  String get code => id.substring(0, 4).toUpperCase();

  int get readyCount => people.where((p) => p.ready).length;
  bool get allReady => people.isNotEmpty && readyCount == people.length;
}

/// Conversa com o servidor da VPS (server/canteai_server.py).
class Online {
  Online({this.url = songListUrl, String? key}) : _key = key;

  final String url;
  String? _key;

  /// Identifica este computador; só ele abre e fecha rodadas.
  Future<String> _ownerKey() async {
    if (_key != null) return _key!;
    final file = File(p.join((await getApplicationSupportDirectory()).path, 'chave.txt'));
    if (!await file.exists()) {
      final random = Random.secure();
      await file.writeAsString(
          List.generate(32, (i) => random.nextInt(16).toRadixString(16)).join());
    }
    return _key = (await file.readAsString()).trim();
  }

  OnlineNight? _parse(http.Response response) {
    final Object? data;
    try {
      data = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw Exception('O servidor da VPS ainda não está no ar.');
    }
    if (data is! Map<String, dynamic>) throw Exception('Resposta inesperada da VPS.');
    if (response.statusCode != 200) throw Exception(data['erro'] ?? 'Erro na VPS.');
    if (data['aberta'] != true) return null;
    return OnlineNight(data['noite'] as String, data['rodadas'] as int, [
      for (final person in data['pessoas'] as List)
        OnlinePerson(person['nome'] as String, person['pronto'] as bool, {
          for (final song in (person['musicas'] as Map).entries)
            int.parse(song.key as String): song.value as String
        })
    ]);
  }

  static const _wait = Duration(seconds: 8);

  Future<OnlineNight?> current() async =>
      _parse(await http.get(Uri.parse('$url/api/noite')).timeout(_wait));

  Future<OnlineNight?> _post(String action, Map<String, Object> body) async =>
      _parse(await http
          .post(Uri.parse('$url/api/$action'),
              headers: {'X-Chave': await _ownerKey()}, body: jsonEncode(body))
          .timeout(_wait));

  Future<OnlineNight?> open(int rounds) => _post('abrir', {'rodadas': rounds});
  Future<void> close() => _post('fechar', {});
}

/// Leva para Vários Cantores o que foi escolhido no celular. A rodada 1 do
/// celular é a rodada atual do jogo; a ordem das pessoas é a ordem de entrada.
/// Quem não completou e salvou todas as músicas fica de fora.
/// Devolve quantas músicas entraram.
Future<int> importNight(Db db, int sessionId, OnlineNight night) async {
  final first = await db.currentRound(sessionId);
  final total = (await db.session('multi'))['total_rounds'] as int;
  final last = first + night.rounds - 1;
  if (last > total) await db.setTotalRounds(sessionId, last);
  final videos = {for (final v in await db.videos()) v['youtube_id'] as String: v['id'] as int};
  var added = 0;
  for (final person in night.people) {
    if (!person.ready) continue;
    await db.addSinger(sessionId, person.name);
    final singer = (await db.singers(sessionId)).firstWhere(
        (s) => (s['name'] as String).toLowerCase() == person.name.toLowerCase())['id'] as int;
    for (final MapEntry(key: round, value: youtubeId) in person.songs.entries) {
      final video = videos[youtubeId];
      if (video == null) continue;
      if (await db.replacePick(singer, video, first + round - 1)) added++;
    }
  }
  return added;
}
