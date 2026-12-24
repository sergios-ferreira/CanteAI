import 'dart:math';

import 'package:flutter/material.dart';

import 'db.dart';
import 'screens/player.dart';
import 'screens/result.dart';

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
  final score = Random().nextInt(101);
  // Grava antes de mostrar, para a nota não se perder se o app for fechado.
  final note = await onScore?.call(score);
  await navigator.push<void>(MaterialPageRoute(
      builder: (_) => ResultScreen(score: score, singer: singer, note: note)));
}
