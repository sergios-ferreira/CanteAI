import 'package:flutter/material.dart';

import '../db.dart';
import '../scaled.dart';
import '../theme.dart';

/// "2026-12-25 16:42:10" → "25/12/2026".
String dateText(String sungAt) =>
    '${sungAt.substring(8, 10)}/${sungAt.substring(5, 7)}/${sungAt.substring(0, 4)}';

/// "2026-12-25 16:42:10" → "25/12/2026 às 16:42".
String dateTimeText(String sungAt) => '${dateText(sungAt)} às ${sungAt.substring(11, 16)}';

/// Todas as notas, separadas por dia.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _rows = Db.instance.history();

  List<Widget> _days(List<DbRow> rows) {
    final widgets = <Widget>[];
    String? day;
    for (final row in rows) {
      final sungAt = row['sung_at'] as String;
      if (dateText(sungAt) != day) {
        day = dateText(sungAt);
        widgets.add(Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 8),
          child: Text(day,
              style: const TextStyle(
                  fontSize: 28, fontWeight: FontWeight.bold, color: AppColors.cyan)),
        ));
      }
      widgets.add(ListTile(
        title: Text('${row['singer']} • ${row['title']}', style: const TextStyle(fontSize: 20)),
        subtitle: Text('${sungAt.substring(11, 16)} • '
            '${row['mode'] == 'multi' ? 'Vários Cantores' : 'Único Cantor'}'),
        trailing: Text('${row['score']}',
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold)),
      ));
    }
    return widgets;
  }

  @override
  Widget build(BuildContext context) {
    return Scaled(child: Scaffold(
      appBar: AppBar(title: const Text('Histórico por data')),
      body: FutureBuilder<List<DbRow>>(
        future: _rows,
        builder: (context, snapshot) {
          final rows = snapshot.data;
          if (rows == null) return const SizedBox.shrink();
          if (rows.isEmpty) return const Center(child: Text('Nenhuma nota guardada ainda.'));
          return ListView(padding: const EdgeInsets.all(24), children: _days(rows));
        },
      ),
    ));
  }
}
