import 'package:flutter/material.dart';

import '../db.dart';
import '../sing.dart';
import '../video_card.dart';
import 'manage.dart';
import 'party.dart';
import 'picker.dart';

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

  Future<void> _search() async {
    final video = await pickSong(context);
    if (video != null && mounted) await sing(context, video);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('CanteAí',
            style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: Color(0xFFFF2E88))),
        actions: [
          TextButton.icon(
            onPressed: _search,
            icon: const Icon(Icons.search),
            label: const Text('Buscar'),
          ),
          TextButton.icon(
            onPressed: () => _open(const PartyScreen()),
            icon: const Icon(Icons.emoji_events),
            label: const Text('Placar'),
          ),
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
          itemBuilder: (_, i) => VideoCard(
            video: videos[i],
            onTap: () => sing(context, videos[i]),
          ),
        ),
      ),
    ];
  }
}
