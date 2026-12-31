import 'dart:math';

import 'package:flutter/material.dart';

import 'db.dart';
import 'license.dart';
import 'license_dialog.dart';
import 'screens/player.dart';
import 'screens/result.dart';
import 'singer_name.dart';

/// Faixas de quem cantou até o fim: média-baixa, média e alta.
const scoreBands = [(30, 54), (55, 79), (80, 100)];

/// Faixas que ainda não saíram neste ciclo de três músicas, e a última de cada cantor.
final _bag = <int>[];
final _lastBand = <String?, int>{};

/// Recomeça o ciclo das faixas.
void resetScores() {
  _bag.clear();
  _lastBand.clear();
}

/// Nas músicas infantis, de 80 a 100. Nas outras, a cada três músicas sai uma nota
/// de cada faixa, em ordem sorteada, evitando repetir a faixa do mesmo cantor.
int drawScore(String? category, [Random? random, String? singer]) {
  final draw = random ?? Random();
  if (category == 'Infantil') return 80 + draw.nextInt(21);
  if (_bag.isEmpty) {
    _bag.addAll([0, 1, 2]);
    _bag.shuffle(draw);
  }
  final other = _bag.indexWhere((band) => band != _lastBand[singer]);
  final band = _bag.removeAt(other < 0 ? 0 : other);
  _lastBand[singer] = band;
  final (low, high) = scoreBands[band];
  return low + draw.nextInt(high - low + 1);
}

/// Nota de quem encerrou a música sem cantar até o fim: de 0 a 20, em qualquer categoria.
int drawQuitScore([Random? random]) => (random ?? Random()).nextInt(21);

/// Toca a música e, se o vídeo chegar ao fim, sorteia e mostra a nota.
/// "Encerrar música" dá uma nota baixa; a seta de voltar não dá nota.
Future<void> sing(BuildContext context, DbRow video,
    {String? singer,
    String? upNext,
    String? leader,
    Future<String?> Function(int score)? onScore}) async {
  final navigator = Navigator.of(context);
  if (!await authorized()) {
    if (context.mounted) await showNotAuthorized(context);
    return;
  }
  if (!await canSing()) {
    if (context.mounted) {
      await showDemoLimit(context, 'As $demoSongsPerDay músicas de hoje já foram cantadas.');
    }
    return;
  }
  if (!context.mounted) return;
  // Fora de Vários Cantores não há cantor definido: pergunta antes de tocar.
  String? solo;
  if (singer == null) {
    solo = await askSingerName(context);
    if (solo == null) return;
  }
  final watched = Stopwatch()..start();
  final end = await navigator.push<SongEnd>(MaterialPageRoute(
      builder: (_) => PlayerScreen(
          video: video, singer: singer ?? solo, upNext: upNext, leader: leader)));
  // Sair pela seta depois de meio minuto também conta na demonstração.
  if (end != null || watched.elapsed.inSeconds >= 30) await countSong();
  if (end == null) return;
  final category = (await Db.instance.categories())
      .where((c) => c['id'] == video['category_id'])
      .firstOrNull?['name'] as String?;
  final score = end == SongEnd.quit ? drawQuitScore() : drawScore(category, null, singer ?? solo);
  // Grava antes de mostrar, para a nota não se perder se o app for fechado.
  // Sem cantor definido, a nota vai para o ranking de Único Cantor.
  if (solo != null) await Db.instance.addSoloScore(video['id'] as int, score, solo);
  final note = await onScore?.call(score);
  await navigator.push<void>(MaterialPageRoute(
      builder: (_) => ResultScreen(score: score, singer: singer ?? solo, note: note)));
}
