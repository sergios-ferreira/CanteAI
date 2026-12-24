import 'package:flutter/material.dart';

import 'db.dart';
import 'movement.dart';

/// Placar de Vários Cantores: nota de cada rodada, média e movimento.
/// "X" é rodada que a pessoa não cantou; "-" é rodada que ainda vem.
class RankingTable extends StatelessWidget {
  const RankingTable({
    super.key,
    required this.ranking,
    required this.before,
    required this.plan,
    required this.totalRounds,
    required this.currentRound,
  });

  final List<DbRow> ranking;
  final List<DbRow> before;
  final List<DbRow> plan;
  final int totalRounds;
  final int currentRound;

  String _cell(Object? singerId, int round) {
    for (final p in plan) {
      if (p['singer_id'] == singerId && p['round'] == round && p['score'] != null) {
        return '${p['score']}';
      }
    }
    return round < currentRound ? 'X' : '-';
  }

  @override
  Widget build(BuildContext context) {
    if (ranking.isEmpty) return const Text('Ninguém cantou ainda.');
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columnSpacing: 24,
        columns: [
          const DataColumn(label: Text('#')),
          const DataColumn(label: Text('Nome')),
          for (var r = 1; r <= totalRounds; r++) DataColumn(label: Text('R$r')),
          const DataColumn(label: Text('Média')),
          const DataColumn(label: Text('')),
        ],
        rows: [
          for (var i = 0; i < ranking.length; i++)
            DataRow(cells: [
              DataCell(Text('${i + 1}º')),
              DataCell(Text(ranking[i]['name'] as String, style: const TextStyle(fontSize: 20))),
              for (var r = 1; r <= totalRounds; r++) DataCell(Text(_cell(ranking[i]['id'], r))),
              DataCell(Text((ranking[i]['average'] as num).toStringAsFixed(1),
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold))),
              DataCell(Text(before.isEmpty
                  ? ''
                  : movementText(movement(before, ranking, ranking[i]['id'] as int)))),
            ]),
        ],
      ),
    );
  }
}
