import 'dart:ui';

import 'package:flutter/material.dart';

import 'covers.dart';
import 'db.dart';
import 'theme.dart';

/// Pôster da música: cresce com o mouse ou o teclado, como num catálogo de filmes.
class VideoCard extends StatefulWidget {
  const VideoCard(
      {super.key, required this.video, required this.onTap, this.category, this.badge});

  final DbRow video;
  final VoidCallback onTap;

  /// Nome da categoria, mostrado nos resultados de busca.
  final String? category;

  /// Botão por cima da capa, no canto.
  final Widget? badge;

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
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Container(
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
                      if (widget.badge != null)
                        Positioned(top: 8, right: 8, child: widget.badge!),
                    ],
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

/// Fileira de pôsteres com título. Com o mouse em cima, aparecem as setas;
/// também dá para arrastar.
class VideoRow extends StatefulWidget {
  const VideoRow(
      {super.key,
      required this.title,
      required this.videos,
      required this.onTap,
      this.onSeeAll});

  final String title;
  final List<DbRow> videos;
  final ValueChanged<DbRow> onTap;

  /// Clique no nome da fileira: abre a lista completa.
  final VoidCallback? onSeeAll;

  @override
  State<VideoRow> createState() => _VideoRowState();
}

class _VideoRowState extends State<VideoRow> {
  final _scroll = ScrollController();
  bool _hovered = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Avança ou volta quase uma tela de pôsteres.
  void _page(int direction) {
    final position = _scroll.position;
    _scroll.animateTo(
        (position.pixels + direction * position.viewportDimension * 0.8)
            .clamp(0.0, position.maxScrollExtent),
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut);
  }

  Widget _arrow(int direction) => Positioned(
        top: 0,
        bottom: 0,
        left: direction < 0 ? 0 : null,
        right: direction > 0 ? 0 : null,
        width: 64,
        child: ListenableBuilder(
          listenable: _scroll,
          builder: (context, child) {
            if (!_scroll.hasClients || !_scroll.position.hasContentDimensions) {
              return const SizedBox.shrink();
            }
            final position = _scroll.position;
            final more = direction < 0
                ? position.pixels > 1
                : position.pixels < position.maxScrollExtent - 1;
            if (!more) return const SizedBox.shrink();
            return Material(
              color: const Color(0x99000000),
              child: InkWell(
                onTap: () => _page(direction),
                child: Tooltip(
                  message: direction < 0 ? 'Voltar' : 'Avançar',
                  child: Icon(direction < 0 ? Icons.chevron_left : Icons.chevron_right,
                      size: 48, color: Colors.white),
                ),
              ),
            );
          },
        ),
      );

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(48, 12, 48, 0),
            child: InkWell(
              onTap: widget.onSeeAll,
              borderRadius: BorderRadius.circular(8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(widget.title,
                      style: const TextStyle(
                          fontFamily: displayFont, fontSize: 24, fontWeight: FontWeight.w800)),
                  if (widget.onSeeAll != null) ...[
                    const SizedBox(width: 16),
                    const Text('Ver todas',
                        style: TextStyle(
                            color: AppColors.cyan, fontSize: 16, fontWeight: FontWeight.w800)),
                    const Icon(Icons.chevron_right, color: AppColors.cyan),
                  ],
                ],
              ),
            ),
          ),
          SizedBox(
            height: 250,
            child: MouseRegion(
              onEnter: (_) => setState(() => _hovered = true),
              onExit: (_) => setState(() => _hovered = false),
              child: Stack(
                children: [
                  ScrollConfiguration(
                    behavior: ScrollConfiguration.of(context).copyWith(
                        dragDevices: PointerDeviceKind.values.toSet(), scrollbars: false),
                    child: ListView.builder(
                      controller: _scroll,
                      scrollDirection: Axis.horizontal,
                      // Os próximos pôsteres já ficam prontos fora da tela.
                      scrollCacheExtent: ScrollCacheExtent.pixels(1500),
                      padding: const EdgeInsets.symmetric(horizontal: 42),
                      itemCount: widget.videos.length,
                      itemBuilder: (_, i) => VideoCard(
                          video: widget.videos[i], onTap: () => widget.onTap(widget.videos[i])),
                    ),
                  ),
                  if (_hovered) ...[_arrow(-1), _arrow(1)],
                ],
              ),
            ),
          ),
        ],
      );
}
