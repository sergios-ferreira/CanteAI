import 'package:flutter/material.dart';

import '../db.dart';
import '../sing.dart';
import '../song_queue.dart';
import '../video_card.dart';
import '../youtube.dart';

/// Tela da música: evita que um clique errado já saia tocando.
class SongScreen extends StatelessWidget {
  const SongScreen({super.key, required this.video, required this.category, required this.related});

  final DbRow video;
  final String category;

  /// Outras músicas da mesma categoria.
  final List<DbRow> related;

  Future<void> _singNow(BuildContext context) async {
    final next = songQueue.value.firstOrNull;
    await sing(context, video, upNext: next == null ? null : 'A seguir: ${next['title']}');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 16),
        children: [
          Wrap(
            spacing: 40,
            runSpacing: 24,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Image.network(
                  thumbnailUrl(video['youtube_id'] as String),
                  width: 544,
                  height: 306,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const CoverFallback(width: 544, height: 306),
                ),
              ),
              SizedBox(
                width: 560,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(category, style: const TextStyle(fontSize: 18, color: Color(0xFF00E5FF))),
                    Text(video['title'] as String,
                        style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w900)),
                    Text(video['artist'] as String,
                        style: const TextStyle(fontSize: 22, color: Colors.white60)),
                    const SizedBox(height: 24),
                    Wrap(
                      spacing: 16,
                      runSpacing: 12,
                      children: [
                        FilledButton.icon(
                          autofocus: true,
                          onPressed: () => _singNow(context),
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('Cantar agora', style: TextStyle(fontSize: 20)),
                        ),
                        OutlinedButton.icon(
                          onPressed: () {
                            enqueueSong(video);
                            ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Adicionada à fila.')));
                          },
                          icon: const Icon(Icons.queue_music),
                          label: const Text('Adicionar à fila', style: TextStyle(fontSize: 20)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (related.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(top: 32, bottom: 8),
              child: Text('Mais de $category',
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            ),
            SizedBox(
              height: 250,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: related.length,
                itemBuilder: (_, i) => VideoCard(
                  video: related[i],
                  onTap: () => Navigator.pushReplacement(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => SongScreen(
                        video: related[i],
                        category: category,
                        related: [video, ...related.where((v) => v['id'] != related[i]['id'])],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
