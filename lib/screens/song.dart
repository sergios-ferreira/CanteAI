import 'package:flutter/material.dart';

import '../covers.dart';
import '../db.dart';
import '../scaled.dart';
import '../sing.dart';
import '../song_queue.dart';
import '../theme.dart';
import '../video_card.dart';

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
    return Scaled(
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(),
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            SizedBox(
              height: 540,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Backdrop(
                    child: Cover(
                        videoId: video['youtube_id'] as String,
                        seed: video['id'] as int,
                        large: true),
                  ),
                  Positioned(
                    left: 48,
                    bottom: 24,
                    width: 760,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(video['title'] as String,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontFamily: displayFont,
                                fontSize: 64,
                                height: 1.05,
                                fontWeight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        Text('${video['artist']}, em $category',
                            style: const TextStyle(fontSize: 22)),
                        const SizedBox(height: 24),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            FilledButton.icon(
                              autofocus: true,
                              style: FilledButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: AppColors.stage),
                              onPressed: () => _singNow(context),
                              icon: const Icon(Icons.play_arrow, size: 28),
                              label: const Text('Cantar agora'),
                            ),
                            Builder(
                              builder: (context) => OutlinedButton.icon(
                                onPressed: () {
                                  enqueueSong(video);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Adicionada à fila.')));
                                },
                                icon: const Icon(Icons.queue_music),
                                label: const Text('Adicionar à fila'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (related.isNotEmpty)
              VideoRow(
                title: 'Mais de $category',
                videos: related,
                onTap: (other) => Navigator.pushReplacement(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => SongScreen(
                      video: other,
                      category: category,
                      related: [video, ...related.where((v) => v['id'] != other['id'])],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
