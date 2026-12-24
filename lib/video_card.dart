import 'package:flutter/material.dart';

import 'db.dart';
import 'youtube.dart';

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
                  errorBuilder: (_, __, ___) =>
                      const CoverFallback(width: double.infinity, height: 165),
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
                child: Text(
                    [video['artist'], widget.category].nonNulls.join(' · '),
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

/// Capa usada quando a miniatura do YouTube não carrega.
class CoverFallback extends StatelessWidget {
  const CoverFallback({super.key, required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [Color(0xFF6A1B9A), Color(0xFFFF2E88)])),
        child: const Center(child: Icon(Icons.mic, size: 56)),
      );
}
