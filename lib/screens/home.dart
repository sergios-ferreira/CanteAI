import 'package:flutter/material.dart';

import '../db.dart';
import '../youtube.dart';
import 'manage.dart';
import 'player.dart';

/// Home no estilo Netflix: uma linha por categoria, rolando para o lado.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<DbRow> _categories = [];
  List<DbRow> _videos = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final categories = await Db.instance.categories();
    final videos = await Db.instance.videos();
    if (!mounted) return;
    setState(() {
      _categories = categories;
      _videos = videos;
    });
  }

  Future<void> _open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('CanteAí',
            style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: Color(0xFFFF2E88))),
        actions: [
          TextButton.icon(
            onPressed: () => _open(const ManageScreen()),
            icon: const Icon(Icons.settings),
            label: const Text('Gerenciar'),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: _videos.isEmpty
          ? const Center(
              child: Text('Nenhuma música ainda. Cadastre em "Gerenciar".',
                  style: TextStyle(fontSize: 22)))
          : ListView(
              padding: const EdgeInsets.symmetric(vertical: 16),
              children: [for (final c in _categories) ..._section(c)],
            ),
    );
  }

  List<Widget> _section(DbRow category) {
    final videos = _videos.where((v) => v['category_id'] == category['id']).toList();
    if (videos.isEmpty) return [];
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
        child: Text(category['name'] as String,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
      ),
      SizedBox(
        height: 250,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: videos.length,
          itemBuilder: (_, i) => _VideoCard(
            video: videos[i],
            onTap: () => _open(PlayerScreen(video: videos[i])),
          ),
        ),
      ),
    ];
  }
}

class _VideoCard extends StatefulWidget {
  const _VideoCard({required this.video, required this.onTap});

  final DbRow video;
  final VoidCallback onTap;

  @override
  State<_VideoCard> createState() => _VideoCardState();
}

class _VideoCardState extends State<_VideoCard> {
  bool _focused = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final video = widget.video;
    final active = _focused || _hovered;
    return Padding(
      padding: const EdgeInsets.all(8),
      child: InkWell(
        onTap: widget.onTap,
        onFocusChange: (v) => setState(() => _focused = v),
        onHover: (v) => setState(() => _hovered = v),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 300,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                width: 3, color: active ? const Color(0xFF00E5FF) : Colors.transparent),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: Image.network(
                  thumbnailUrl(video['youtube_id'] as String),
                  height: 165,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    height: 165,
                    decoration: const BoxDecoration(
                        gradient: LinearGradient(colors: [Color(0xFF6A1B9A), Color(0xFFFF2E88)])),
                    child: const Center(child: Icon(Icons.mic, size: 56)),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
                child: Text(video['title'] as String,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(video['artist'] as String,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white60)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
