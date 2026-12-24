import 'package:flutter/material.dart';

import '../scaled.dart';
import '../db.dart';
import '../search.dart';
import '../video_card.dart';

/// Abre a busca e devolve a música escolhida (ou null).
Future<DbRow?> pickSong(BuildContext context, {String title = 'Buscar música'}) =>
    Navigator.push<DbRow>(context, MaterialPageRoute(builder: (_) => PickerScreen(title: title)));

class PickerScreen extends StatefulWidget {
  const PickerScreen({super.key, required this.title});

  final String title;

  @override
  State<PickerScreen> createState() => _PickerScreenState();
}

class _PickerScreenState extends State<PickerScreen> {
  List<DbRow> _videos = [];
  Map<Object?, String> _categories = {};
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final videos = await Db.instance.videos(playable: true);
    final categories = await Db.instance.categories();
    if (!mounted) return;
    setState(() {
      _videos = videos;
      _categories = {for (final c in categories) c['id']: c['name'] as String};
    });
  }

  @override
  Widget build(BuildContext context) {
    final found = _videos
        .where((v) => matchesQuery(_query, [
              v['title'] as String,
              v['artist'] as String,
              _categories[v['category_id']] ?? '',
            ]))
        .toList();
    return Scaled(child: Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              autofocus: true,
              style: const TextStyle(fontSize: 22),
              decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search), hintText: 'Música, artista ou categoria'),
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
                      onTap: () => Navigator.pop(context, found[i]),
                    ),
                  ),
          ),
        ],
      ),
    ));
  }
}
