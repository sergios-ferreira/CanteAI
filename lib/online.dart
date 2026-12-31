import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'db.dart';
import 'machine.dart';
import 'screens/song_list.dart';

/// Quem entrou pelo celular. [songs] é rodada (a partir de 1) → ID do vídeo.
class OnlinePerson {
  OnlinePerson(this.name, this.ready, this.songs,
      {this.fresh = const {}, this.refused = const []});
  final String name;
  final bool ready;
  final Map<int, String> songs;

  /// Escolhidas no YouTube, que talvez ainda não estejam no catálogo.
  final Map<String, NewSong> fresh;

  /// Títulos que não tocaram e a pessoa precisa trocar.
  final List<String> refused;
}

class NewSong {
  NewSong(this.title, this.artist, this.category, {this.ai, this.reason});
  final String title;
  final String artist;
  final String category;

  /// Como está a IA: 'pendente', 'ok', 'falhou' ou null (sem IA).
  final String? ai;
  final String? reason;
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

/// O servidor respondeu que não.
class Refusal implements Exception {
  Refusal(this.message);
  final String message;
}

/// Conversa com o servidor da VPS (server/canteai_server.py).
class Online {
  Online({this.url = songListUrl, String? key}) : _key = key;

  final String url;
  String? _key;

  /// Endereço do QR Code: quem ler fica nesta rodada.
  String roundUrl(OnlineNight night) => '$url?r=${night.id}';

  /// Identifica este computador; só ele controla as rodadas que criou.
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
        }, fresh: {
          for (final song in ((person['novas'] ?? {}) as Map).entries)
            song.key as String: NewSong(song.value['titulo'] as String,
                song.value['artista'] as String, song.value['categoria'] as String,
                ai: song.value['ia'] as String?, reason: song.value['motivo'] as String?)
        }, refused: [
          for (final title in ((person['recusadas'] ?? {}) as Map).values) title as String
        ])
    ]);
  }

  static const _wait = Duration(seconds: 8);

  /// A licença vale nesta máquina? Nulo: sem resposta que dê para confiar.
  Future<bool?> authorized(String machine) async {
    try {
      final response = await http
          .post(Uri.parse('$url/api/conferir'),
              headers: {'X-Chave': await _ownerKey()}, body: jsonEncode({'maquina': machine}))
          .timeout(const Duration(seconds: 4));
      if (response.statusCode != 200) return null;
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      return data is Map && data['vip'] is bool ? data['vip'] as bool : null;
    } catch (_) {
      return null;
    }
  }

  /// Demonstração: quantas músicas restam hoje nesta máquina; [use] gasta uma.
  /// Nulo sem internet; -1 se o servidor ainda é o de antes da contagem.
  Future<int?> demoLeft(String machine, {bool use = false}) async {
    try {
      final response = await http
          .post(Uri.parse('$url/api/demo'), body: jsonEncode({'maquina': machine, 'usar': use}))
          .timeout(const Duration(seconds: 6));
      // O servidor antigo toma o pedido por uma rodada que não existe.
      if (response.statusCode == 409 || response.statusCode == 404) return -1;
      if (response.statusCode != 200) return null;
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      return data is Map && data['restam'] is int ? data['restam'] as int : null;
    } catch (_) {
      return null;
    }
  }

  /// Prende a chave VIP a este computador.
  Future<void> activate(String name, String key, String machine) async {
    final response = await http
        .post(Uri.parse('$url/api/licenca'),
            headers: {'X-Chave': await _ownerKey()},
            body: jsonEncode({'nome': name, 'chave': key, 'maquina': machine}))
        .timeout(_wait);
    Object? data;
    try {
      data = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      data = null;
    }
    if (response.statusCode == 200 && data is Map && data['vip'] == true) return;
    // 404: servidor de antes das chaves.
    throw Refusal(data is Map && response.statusCode != 404
        ? '${data['erro']}'
        : 'O servidor ainda não aceita chaves.');
  }

  Future<OnlineNight?> current() async =>
      _parse(await http
          .get(Uri.parse('$url/api/noite'), headers: {'X-Chave': await _ownerKey()})
          .timeout(_wait));

  Future<OnlineNight?> _post(String action, Map<String, Object> body) async =>
      _parse(await http
          .post(Uri.parse('$url/api/$action'),
              headers: {'X-Chave': await _ownerKey()}, body: jsonEncode(body))
          .timeout(_wait));

  Future<OnlineNight?> open(int rounds, [List<String> categories = const []]) async => _post(
      'abrir', {'rodadas': rounds, 'categorias': categories, 'maquina': await readMachine() ?? ''});

  /// Vídeos que não tocam: saem da lista do celular e quem pediu escolhe outro.
  Future<OnlineNight?> reject(List<String> videos) => _post('recusar', {'videos': videos});

  /// Músicas novas do catálogo, para o celular mostrar como do app.
  Future<void> share(List<List<String>> songs) async {
    for (var i = 0; i < songs.length; i += 20) {
      await _post('acrescentar', {'musicas': songs.sublist(i, min(i + 20, songs.length))});
    }
  }
  Future<void> close() => _post('fechar', {});
}

/// Leva para Vários Cantores o que foi escolhido no celular. A rodada 1 do
/// celular é a rodada atual do jogo; a ordem das pessoas é a ordem de entrada.
/// Quem não completou e salvou todas as músicas fica de fora.
/// Música escolhida no YouTube entra no catálogo (e a categoria, se faltar);
/// cada uma é informada em [added] como [categoria, título, artista, vídeo].
/// Devolve quantas músicas entraram no jogo.
Future<int> importNight(Db db, int sessionId, OnlineNight night,
    {void Function(List<String>)? added}) async {
  final first = await db.currentRound(sessionId);
  final total = (await db.session('multi'))['total_rounds'] as int;
  final last = first + night.rounds - 1;
  if (last > total) await db.setTotalRounds(sessionId, last);
  final videos = {for (final v in await db.videos()) v['youtube_id'] as String: v['id'] as int};
  var count = 0;
  for (final person in night.people) {
    if (!person.ready) continue;
    await db.addSinger(sessionId, person.name);
    final singer = (await db.singers(sessionId)).firstWhere(
        (s) => (s['name'] as String).toLowerCase() == person.name.toLowerCase())['id'] as int;
    for (final MapEntry(key: round, value: youtubeId) in person.songs.entries) {
      var video = videos[youtubeId];
      final fresh = person.fresh[youtubeId];
      if (video == null && fresh != null) {
        video = videos[youtubeId] = await db.addSong(
            fresh.category, fresh.title, fresh.artist, youtubeId);
        added?.call([fresh.category, fresh.title.toUpperCase(), fresh.artist.toUpperCase(), youtubeId]);
      }
      if (video == null) continue;
      if (await db.replacePick(singer, video, first + round - 1)) count++;
    }
  }
  return count;
}
