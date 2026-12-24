import 'package:flutter/material.dart';

import 'covers.dart';
import 'db.dart';
import 'theme.dart';

/// Pôster da música: cresce com o mouse ou o teclado, como num catálogo de filmes.
class VideoCard extends StatefulWidget {
  const VideoCard({super.key, required this.video, required this.onTap, this.category});

  final DbRow video;
  final VoidCallback onTap;

  /// Nome da categoria, mostrado nos resultados de busca.
  final String? category;

  @override
  State<VideoCard> createState() => _VideoCardState();
}

class _VideoCardState extends State<VideoCard> {
  bool _focused = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final video = widget.video;
    final active = _focused || _hovered;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
      child: AnimatedScale(
        scale: active ? 1.08 : 1,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        child: SizedBox(
          width: 288,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: widget.onTap,
            onFocusChange: (v) => setState(() => _focused = v),
            onHover: (v) => setState(() => _hovered = v),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: const [
                        BoxShadow(color: Colors.black87, blurRadius: 18, offset: Offset(0, 8))
                      ],
                    ),
                    foregroundDecoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                          width: active ? 3 : 1,
                          color: active ? Colors.white : const Color(0x22FFFFFF)),
                    ),
                    child: Cover(
                        videoId: video['youtube_id'] as String, seed: video['id'] as int),
                  ),
                ),
                const SizedBox(height: 10),
                Text(video['title'] as String,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                Text([video['artist'], widget.category].nonNulls.join(', '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.muted)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Fileira de pôsteres com título.
class VideoRow extends StatelessWidget {
  const VideoRow({super.key, required this.title, required this.videos, required this.onTap});

  final String title;
  final List<DbRow> videos;
  final ValueChanged<DbRow> onTap;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(48, 12, 48, 0),
            child: Text(title,
                style: const TextStyle(
                    fontFamily: displayFont, fontSize: 24, fontWeight: FontWeight.w800)),
          ),
          SizedBox(
            height: 250,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 42),
              itemCount: videos.length,
              itemBuilder: (_, i) => VideoCard(video: videos[i], onTap: () => onTap(videos[i])),
            ),
          ),
        ],
      );
}
