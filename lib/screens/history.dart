import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../db.dart';
import '../scaled.dart';
import '../theme.dart';

/// "2026-12-25 16:42:10" → "25/12/2026".
String dateText(String sungAt) =>
    '${sungAt.substring(8, 10)}/${sungAt.substring(5, 7)}/${sungAt.substring(0, 4)}';

/// "2026-12-25 16:42:10" → "25/12/2026 às 16:42".
String dateTimeText(String sungAt) => '${dateText(sungAt)} às ${sungAt.substring(11, 16)}';

const _dayHeight = 56.0;
const _rowHeight = 72.0;

/// Divide as notas em páginas que cabem em [height], sem precisar rolar. Cada item
/// é o dia (texto) ou uma nota; a página sempre começa dizendo de que dia é.
List<List<Object>> paginate(List<DbRow> rows, double height) {
  final pages = <List<Object>>[];
  var used = 0.0;
  String? day;
  for (final row in rows) {
    final date = dateText(row['sung_at'] as String);
    final cost = _rowHeight + (date == day ? 0 : _dayHeight);
    if (pages.isEmpty || used + cost > height && pages.last.isNotEmpty) {
      pages.add([]);
      used = 0;
      day = null;
    }
    if (date != day) {
      pages.last.add(day = date);
      used += _dayHeight;
    }
    pages.last.add(row);
    used += _rowHeight;
  }
  return pages;
}

/// Todas as notas, separadas por dia, uma página por vez.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, this.rows});

  /// Só os testes passam; o app lê do banco.
  final List<DbRow>? rows;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late final _rows = widget.rows == null ? Db.instance.history() : Future.value(widget.rows!);
  int _page = 0;

  Widget _item(Object item) {
    if (item is String) {
      return SizedBox(
        height: _dayHeight,
        child: Align(
          alignment: Alignment.bottomLeft,
          child: Padding(
            padding: const EdgeInsets.only(left: 16, bottom: 4),
            child: Text(item,
                style: const TextStyle(
                    fontSize: 26, fontWeight: FontWeight.bold, color: AppColors.cyan)),
          ),
        ),
      );
    }
    final row = item as DbRow;
    final sungAt = row['sung_at'] as String;
    return SizedBox(
      height: _rowHeight,
      child: ListTile(
        title: Text('${row['singer']} • ${row['title']}',
            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20)),
        subtitle: Text(
            '${sungAt.substring(11, 16)} • '
            '${row['mode'] == 'multi' ? 'Vários Cantores' : 'Único Cantor'}',
            maxLines: 1),
        trailing: Text('${row['score']}',
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _pages(List<DbRow> rows) => LayoutBuilder(builder: (context, box) {
        const footer = 72.0;
        final pages = paginate(rows, box.maxHeight - footer - 16);
        final page = _page.clamp(0, pages.length - 1);
        final previous = page > 0 ? () => setState(() => _page = page - 1) : null;
        final next = page < pages.length - 1 ? () => setState(() => _page = page + 1) : null;
        // As setas do teclado também trocam de página.
        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.arrowLeft): () => previous?.call(),
            const SingleActivator(LogicalKeyboardKey.arrowRight): () => next?.call(),
          },
          child: Focus(
            autofocus: true,
            child: Column(
              children: [
                Expanded(
                  // Só rola se a janela for baixa demais até para uma nota.
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                    children: [for (final item in pages[page]) _item(item)],
                  ),
                ),
                SizedBox(
                  height: footer,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      OutlinedButton.icon(
                          onPressed: previous,
                          icon: const Icon(Icons.chevron_left),
                          label: const Text('Anterior')),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Text('Página ${page + 1} de ${pages.length}',
                            style: const TextStyle(fontSize: 18)),
                      ),
                      OutlinedButton.icon(
                          onPressed: next,
                          icon: const Icon(Icons.chevron_right),
                          label: const Text('Próxima')),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      });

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
          return _pages(rows);
        },
      ),
    ));
  }
}
