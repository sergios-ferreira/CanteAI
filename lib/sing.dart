import 'dart:math';

import 'package:flutter/material.dart';

import 'db.dart';
import 'screens/player.dart';
import 'screens/result.dart';

/// Nota de 0 a 100; nas músicas infantis, de 80 a 100.
int drawScore(String? category, [Random? random]) {
  final draw = random ?? Random();
  return category == 'Infantil' ? 80 + draw.nextInt(21) : draw.nextInt(101);
}

/// Toca a música e, se o vídeo chegar ao fim, sorteia e mostra a nota.
/// Quem voltar antes do fim não recebe nota.
Future<void> sing(BuildContext context, DbRow video,
    {String? singer,
    String? upNext,
    String? leader,
    Future<String?> Function(int score)? onScore}) async {
  final navigator = Navigator.of(context);
  final ended = await navigator.push<bool>(MaterialPageRoute(
      builder: (_) => PlayerScreen(
          video: video, singer: singer, upNext: upNext, leader: leader)));
  if (ended != true) return;
  final category = (await Db.instance.categories())
      .where((c) => c['id'] == video['category_id'])
      .firstOrNull?['name'] as String?;
  final score = drawScore(category);
  // Grava antes de mostrar, para a nota não se perder se o app for fechado.
  final note = await onScore?.call(score);
  await navigator.push<void>(MaterialPageRoute(
      builder: (_) => ResultScreen(score: score, singer: singer, note: note)));
}
