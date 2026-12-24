import 'package:flutter/material.dart';

import '../covers.dart';
import '../db.dart';
import '../scaled.dart';
import '../sing.dart';
import '../song_queue.dart';
import '../theme.dart';
import '../turn.dart';
import '../video_card.dart';
import 'manage.dart';
import 'party.dart';
import 'picker.dart';
import 'queue.dart';
import 'song.dart';

/// Menu no topo, destaque em tela cheia e uma fileira por categoria.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scroll = ScrollController();
  List<DbRow> _categories = [];
  List<DbRow> _videos = [];
  List<DbRow> _ranking = [];
  DbRow? _next;
  int _sessionId = 0;
  int _totalRounds = 3;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final db = Db.instance;
    final categories = await db.categories();
    final videos = await db.videos();
    final session = await db.session('multi');
    final id = session['id'] as int;
    final total = session['total_rounds'] as int;
    final ranking = await db.ranking(id);
    var next = await db.nextTurn(id);
    // Mesma regra do placar: só dá play depois que todos escolheram.
    for (final singer in await db.singers(id)) {
      if ((await db.missingRounds(id, singer['id'] as int, total)).isNotEmpty) next = null;
    }
    if (!mounted) return;
    setState(() {
      _categories = categories;
      _videos = videos;
      _ranking = ranking;
      _next = next;
      _sessionId = id;
      _totalRounds = total;
    });
  }

  /// As telas podem mudar músicas e placar, então recarrega na volta.
  Future<void> _open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));
    await _load();
  }

  String _categoryName(Object? id) =>
      _categories.where((c) => c['id'] == id).firstOrNull?['name'] as String? ?? '';

  Future<void> _openSong(DbRow video) => _open(SongScreen(
        video: video,
        category: _categoryName(video['category_id']),
        related: _videos
            .where((v) => v['category_id'] == video['category_id'] && v['id'] != video['id'])
            .toList(),
      ));

  Future<void> _search() async {
    final video = await pickSong(context);
    if (video != null && mounted) await _openSong(video);
  }

  Widget _navItem(String label, VoidCallback onTap, {bool selected = false}) => TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: selected ? Colors.white : AppColors.muted,
          textStyle: TextStyle(
              fontFamily: 'Figtree',
              fontSize: 17,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600),
        ),
        child: Text(label),
      );

  Widget _topBar() => Container(
        height: 92,
        padding: const EdgeInsets.fromLTRB(48, 0, 36, 16),
        decoration: const BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xE60B0910), Color(0x000B0910)])),
        child: Row(
          children: [
            const Text('CanteAí',
                style: TextStyle(
                    fontFamily: displayFont,
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    color: AppColors.neon)),
            const SizedBox(width: 32),
            _navItem('Início', () {
              if (_scroll.hasClients) _scroll.jumpTo(0);
            }, selected: true),
            _navItem('Fila', () => _open(const QueueScreen())),
            _navItem('Placar', () => _open(const PartyScreen())),
            const Spacer(),
            IconButton(tooltip: 'Buscar', icon: const Icon(Icons.search), onPressed: _search),
            const SizedBox(width: 8),
            _navItem('Gerenciar', () => _open(const ManageScreen())),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final recent = [..._videos]..sort((a, b) => (b['id'] as int).compareTo(a['id'] as int));
    return Scaled(
      child: Scaffold(
        body: Stack(
          children: [
            ListView(
              controller: _scroll,
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                _hero(_next ?? recent.firstOrNull),
                if (recent.isNotEmpty)
                  VideoRow(
                      title: 'Recém adicionadas',
                      videos: recent.take(10).toList(),
                      onTap: _openSong),
                for (final c in _categories)
                  if (_videos.any((v) => v['category_id'] == c['id']))
                    VideoRow(
                        title: c['name'] as String,
                        videos: _videos.where((v) => v['category_id'] == c['id']).toList(),
                        onTap: _openSong),
              ],
            ),
            Positioned(top: 0, left: 0, right: 0, child: _topBar()),
          ],
        ),
      ),
    );
  }

  /// Próximo a cantar no Multiplayer ou, sem isso, a música mais nova.
  Widget _hero(DbRow? video) {
    final next = _next;
    return SizedBox(
      height: 500,
      child: Backdrop(
        child: video == null
            ? const StageArt(seed: 0)
            : Cover(videoId: video['youtube_id'] as String, seed: video['id'] as int, large: true),
      ).withContent(
        Padding(
          padding: const EdgeInsets.fromLTRB(48, 100, 48, 24),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: _heroText(video, next),
                ),
              ),
              if (_ranking.isNotEmpty) _scorePanel(),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _heroText(DbRow? video, DbRow? next) {
    Text title(String text) => Text(text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
            fontFamily: displayFont, fontSize: 64, height: 1.05, fontWeight: FontWeight.w800));
    Text line(String text) => Text(text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 22, color: AppColors.light));
    if (video == null) {
      return [
        title('Monte o seu repertório'),
        line('Cadastre a primeira música com um link do YouTube.'),
        const SizedBox(height: 20),
        FilledButton.icon(
            onPressed: () => _open(const ManageScreen()),
            icon: const Icon(Icons.add),
            label: const Text('Cadastrar música')),
      ];
    }
    return [
      title(next != null ? next['singer'] as String : video['title'] as String),
      const SizedBox(height: 8),
      line(next != null
          ? 'Sua vez, rodada ${next['round']} de $_totalRounds: ${next['title']}'
          : video['artist'] as String),
      const SizedBox(height: 24),
      Row(
        children: [
          FilledButton.icon(
            style: FilledButton.styleFrom(
                backgroundColor: Colors.white, foregroundColor: AppColors.stage),
            onPressed: () async {
              if (next != null) {
                await playTurn(context, _sessionId, next);
              } else {
                final queued = songQueue.value.firstOrNull;
                await sing(context, video,
                    upNext: queued == null ? null : 'A seguir: ${queued['title']}');
              }
              await _load();
            },
            icon: const Icon(Icons.play_arrow, size: 28),
            label: Text(next != null ? 'Dar play' : 'Cantar agora'),
          ),
          if (next == null) ...[
            const SizedBox(width: 12),
            OutlinedButton.icon(
                onPressed: () => _openSong(video),
                icon: const Icon(Icons.info_outline),
                label: const Text('Ver música')),
          ],
        ],
      ),
    ];
  }

  Widget _scorePanel() => Container(
        width: 300,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xCC1A1426),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0x33FFFFFF)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Placar da noite',
                style: TextStyle(
                    fontFamily: displayFont, fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            for (var i = 0; i < _ranking.length && i < 3; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                        child: Text('${i + 1}º ${_ranking[i]['name']}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 19))),
                    Text((_ranking[i]['average'] as num).toStringAsFixed(1),
                        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
          ],
        ),
      );
}

extension on Widget {
  /// Coloca o conteúdo por cima do fundo.
  Widget withContent(Widget content) =>
      Stack(fit: StackFit.expand, children: [this, content]);
}
