import 'package:flutter/material.dart';

import '../db.dart';
import '../turn.dart';
import '../video_card.dart';
import 'manage.dart';
import 'party.dart';
import 'picker.dart';
import 'queue.dart';
import 'song.dart';

/// Menu ao lado, destaque de quem vem a seguir e uma linha por categoria.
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

  Widget _menuItem(IconData icon, String label, VoidCallback onTap, {bool selected = false}) =>
      ListTile(
        leading: Icon(icon),
        title: Text(label),
        selected: selected,
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      );

  @override
  Widget build(BuildContext context) {
    final recent = [..._videos]..sort((a, b) => (b['id'] as int).compareTo(a['id'] as int));
    return Scaffold(
      body: Row(
        children: [
          SizedBox(
            width: 200,
            child: Material(
              color: const Color(0xFF171226),
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(8, 12, 8, 24),
                    child: Text('CanteAí',
                        style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFFFF2E88))),
                  ),
                  _menuItem(Icons.home, 'Início', () {
                    if (_scroll.hasClients) _scroll.jumpTo(0);
                  }, selected: true),
                  _menuItem(Icons.search, 'Buscar', _search),
                  _menuItem(Icons.queue_music, 'Fila', () => _open(const QueueScreen())),
                  _menuItem(Icons.emoji_events, 'Placar', () => _open(const PartyScreen())),
                  _menuItem(Icons.settings, 'Gerenciar', () => _open(const ManageScreen())),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.symmetric(vertical: 16),
              children: [
                if (_next != null || _ranking.isNotEmpty) _hero(),
                if (_videos.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(48),
                    child: Text('Nenhuma música ainda. Cadastre em "Gerenciar".',
                        textAlign: TextAlign.center, style: TextStyle(fontSize: 22)),
                  )
                else
                  ..._row('Recém adicionadas', recent.take(10).toList()),
                for (final c in _categories)
                  ..._row(c['name'] as String,
                      _videos.where((v) => v['category_id'] == c['id']).toList()),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _hero() {
    final next = _next;
    return Container(
      margin: const EdgeInsets.fromLTRB(24, 0, 24, 8),
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
          color: const Color(0xFF2A1247), borderRadius: BorderRadius.circular(20)),
      child: Row(
        children: [
          Expanded(
            child: next == null
                ? const Text('Placar da noite',
                    style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Próximo no palco, rodada ${next['round']} de $_totalRounds',
                          style: const TextStyle(color: Color(0xFF00E5FF))),
                      Text(next['singer'] as String,
                          style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w900)),
                      Text('${next['title']} · ${next['artist']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 18)),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () async {
                          await playTurn(context, _sessionId, next);
                          await _load();
                        },
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('Dar play'),
                      ),
                    ],
                  ),
          ),
          const SizedBox(width: 24),
          SizedBox(
            width: 280,
            child: Column(
              children: [
                for (var i = 0; i < _ranking.length && i < 3; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                            child: Text('${i + 1}º ${_ranking[i]['name']}',
                                style: const TextStyle(fontSize: 20))),
                        Text((_ranking[i]['average'] as num).toStringAsFixed(1),
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _row(String title, List<DbRow> videos) {
    if (videos.isEmpty) return [];
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
        child: Text(title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
      ),
      SizedBox(
        height: 250,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: videos.length,
          itemBuilder: (_, i) => VideoCard(video: videos[i], onTap: () => _openSong(videos[i])),
        ),
      ),
    ];
  }
}
