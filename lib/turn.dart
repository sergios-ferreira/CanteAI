import 'package:flutter/material.dart';

import 'db.dart';
import 'movement.dart';
import 'screens/round_summary.dart';
import 'sing.dart';

/// Canta a próxima apresentação de Vários Cantores e, no fim da rodada, mostra o ranking.
Future<void> playTurn(BuildContext context, int sessionId, DbRow turn) async {
  final singerId = turn['singer_id'] as int;
  final round = turn['round'] as int;
  final ranking = await Db.instance.ranking(sessionId);
  if (!context.mounted) return;
  var sang = false;
  await sing(context, turn,
      singer: turn['singer'] as String,
      upNext: 'Rodada $round: ${turn['singer']}',
      leader: ranking.isEmpty
          ? null
          : 'Líder: ${ranking.first['name']}, '
              '${(ranking.first['average'] as num).toStringAsFixed(1)}', onScore: (score) async {
    final before = await Db.instance.ranking(sessionId);
    await Db.instance.scoreQueued(turn['queue_id'] as int, score);
    final after = await Db.instance.ranking(sessionId);
    sang = true;
    final position = after.indexWhere((r) => r['id'] == singerId) + 1;
    return '$positionº no ranking, ${movementText(movement(before, after, singerId))}';
  });
  // Última pessoa da rodada: mostra quem subiu e desceu.
  final following = await Db.instance.nextTurn(sessionId);
  if (sang && context.mounted && (following == null || following['round'] != round)) {
    await Navigator.push<void>(context,
        MaterialPageRoute(builder: (_) => RoundSummaryScreen(sessionId: sessionId, round: round)));
  }
}
