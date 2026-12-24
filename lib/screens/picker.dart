import 'package:flutter/material.dart';

import '../scaled.dart';
import '../db.dart';
import '../search.dart';
import '../song_queue.dart';
import '../theme.dart';
import '../video_card.dart';

/// Fila que a busca alimenta direto, sem sair da tela.
class QueueTarget {
  const QueueTarget({required this.videoIds, required this.add, required this.remove});

  final Future<Set<int>> Function() videoIds;
  final Future<void> Function(DbRow video) add;
  final Future<void> Function(DbRow video) remove;
}

/// A fila comum (aba Fila).
final commonQueue = QueueTarget(
  videoIds: () async => {for (final v in songQueue.value) v['id'] as int},
  add: (video) async => enqueueSong(video),
  remove: (video) async {
    final index = songQueue.value.lastIndexWhere((v) => v['id'] == video['id']);
    if (index >= 0) removeFromQueue(index);
  },
);

/// Abre a busca e devolve a música escolhida (ou null).
/// Com [queue], cada resultado ganha o botão de fila. Com [keepOpen], clicar na
/// música também adiciona e a busca só fecha no botão de voltar.
Future<DbRow?> pickSong(BuildContext context,
        {String title = 'Buscar música',
        QueueTarget? queue,
        bool keepOpen = false,
        Object? categoryId}) =>
    Navigator.push<DbRow>(
        context,
        MaterialPageRoute(
            builder: (_) => PickerScreen(
                title: title, queue: queue, keepOpen: keepOpen, categoryId: categoryId)));

class PickerScreen extends StatefulWidget {
  const PickerScreen(
      {super.key, required this.title, this.queue, this.keepOpen = false, this.categoryId});

  final String title;
  final QueueTarget? queue;
  final bool keepOpen;

  /// Mostra só as músicas desta categoria.
  final Object? categoryId;

  @override
  State<PickerScreen> createState() => _PickerScreenState();
}

class _PickerScreenState extends State<PickerScreen> {
  List<DbRow> _videos = [];
  Map<Object?, String> _categories = {};
  String _query = '';
  Set<int> _queued = {};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final videos = await Db.instance.videos(playable: true);
    final categories = await Db.instance.categories();
    final queued = await widget.queue?.videoIds() ?? <int>{};
    if (!mounted) return;
    setState(() {
      _queued = queued;
      _videos = videos;
      _categories = {for (final c in categories) c['id']: c['name'] as String};
    });
  }

  Future<void> _toggle(DbRow video) async {
    // Dois cliques seguidos não podem entrar duas vezes.
    if (_busy) return;
    _busy = true;
    final queue = widget.queue!;
    if (_queued.contains(video['id'])) {
      await queue.remove(video);
    } else {
      await queue.add(video);
    }
    final queued = await queue.videoIds();
    _busy = false;
    if (mounted) setState(() => _queued = queued);
  }

  Widget _queueButton(DbRow video) {
    final inside = _queued.contains(video['id']);
    return Tooltip(
      message: inside ? 'Tirar da fila' : 'Adicionar à fila',
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          textStyle: const TextStyle(fontFamily: 'Figtree', fontSize: 14, fontWeight: FontWeight.w800),
          backgroundColor: inside ? AppColors.cyan : AppColors.neon,
          foregroundColor: inside ? AppColors.stage : Colors.white,
        ),
        onPressed: () => _toggle(video),
        icon: Icon(inside ? Icons.close : Icons.playlist_add, size: 18),
        label: Text(inside ? 'Na fila' : 'Adicionar à fila'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final found = _videos
        .where((v) => widget.categoryId == null || v['category_id'] == widget.categoryId)
        .where((v) => matchesQuery(_query, [
              v['title'] as String,
              v['artist'] as String,
              _categories[v['category_id']] ?? '',
            ]))
        .toList();
    return Scaled(child: Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          if (widget.queue != null && _queued.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 24),
              child: Text('${_queued.length} na fila',
                  style: const TextStyle(fontSize: 20, color: AppColors.cyan)),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              autofocus: true,
              style: const TextStyle(fontSize: 22),
              decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: widget.categoryId == null
                      ? 'Música, artista ou categoria'
                      : 'Buscar em ${widget.title}'),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: found.isEmpty
                ? const Center(child: Text('Nada encontrado.', style: TextStyle(fontSize: 20)))
                : GridView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 310, mainAxisExtent: 250),
                    itemCount: found.length,
                    itemBuilder: (_, i) => VideoCard(
                      video: found[i],
                      category: _categories[found[i]['category_id']],
                      badge: widget.queue == null ? null : _queueButton(found[i]),
                      onTap: () {
                        if (!widget.keepOpen) {
                          Navigator.pop(context, found[i]);
                        } else if (!_queued.contains(found[i]['id'])) {
                          _toggle(found[i]);
                        }
                      },
                    ),
                  ),
          ),
        ],
      ),
    ));
  }
}
