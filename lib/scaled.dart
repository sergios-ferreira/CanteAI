import 'package:flutter/material.dart';

/// Desenha a tela numa base de 1280 de largura e amplia ou reduz para caber,
/// para tudo ficar proporcional no notebook e no projetor.
/// O player não usa, para o vídeo não perder nitidez.
class Scaled extends StatelessWidget {
  const Scaled({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final scale = (box.maxWidth / 1280).clamp(0.6, 3.0);
        final size = Size(box.maxWidth / scale, box.maxHeight / scale);
        return FittedBox(
          fit: BoxFit.fill,
          child: SizedBox.fromSize(
            size: size,
            child: MediaQuery(data: MediaQuery.of(context).copyWith(size: size), child: child),
          ),
        );
      });
}
