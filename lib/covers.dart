import 'dart:math';

import 'package:flutter/material.dart';

import 'youtube.dart';

/// Capa da música: miniatura do YouTube ou, se não carregar, um palco desenhado.
class Cover extends StatelessWidget {
  const Cover({super.key, required this.videoId, required this.seed, this.large = false});

  final String videoId;
  final int seed;

  /// Tenta a miniatura em alta resolução, para os destaques.
  final bool large;

  Widget _image(String url, Widget Function() onError) => Image.network(
        url,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        filterQuality: FilterQuality.medium,
        // Enquanto a capa não chega, fica o palco com o microfone.
        frameBuilder: (_, child, frame, alreadyLoaded) => alreadyLoaded
            ? child
            : AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: frame == null
                    ? SizedBox.expand(child: StageArt(seed: seed))
                    : SizedBox.expand(key: const ValueKey('capa'), child: child),
              ),
        errorBuilder: (_, __, ___) => onError(),
      );

  @override
  Widget build(BuildContext context) {
    Widget normal() => _image(thumbnailUrl(videoId), () => StageArt(seed: seed, mic: !large));
    if (!large) return normal();
    // Nem todo vídeo tem a versão grande.
    return _image('https://i.ytimg.com/vi/$videoId/maxresdefault.jpg', normal);
  }
}

/// Palco com refletores e luzes desfocadas. A cor muda conforme o [seed].
class StageArt extends StatelessWidget {
  const StageArt({super.key, required this.seed, this.mic = true});

  final int seed;
  final bool mic;

  @override
  Widget build(BuildContext context) => ClipRect(
        child: CustomPaint(
          painter: _StagePainter(seed),
          child: mic
              ? const Align(
                  alignment: Alignment(0.25, -0.1),
                  child: FractionallySizedBox(
                    heightFactor: 0.45,
                    child: FittedBox(child: Icon(Icons.mic_external_on, color: Color(0xDDFFFFFF))),
                  ),
                )
              : const SizedBox.expand(),
        ),
      );
}

class _StagePainter extends CustomPainter {
  _StagePainter(this.seed);

  final int seed;

  static const _hues = [330.0, 265.0, 205.0, 20.0, 290.0, 175.0];

  @override
  void paint(Canvas canvas, Size size) {
    final random = Random(seed);
    final hue = _hues[seed.abs() % _hues.length];
    Color tone(double shift, double light, [double alpha = 1]) =>
        HSLColor.fromAHSL(alpha, (hue + shift) % 360, 0.75, light).toColor();
    final rect = Offset.zero & size;
    canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [tone(0, 0.08), tone(20, 0.20), tone(0, 0.05)],
          ).createShader(rect));
    // Refletores.
    for (var i = 0; i < 3; i++) {
      final top = Offset(size.width * (0.2 + 0.3 * i), -size.height * 0.1);
      final foot = size.width * (0.1 + random.nextDouble() * 0.8);
      final beam = Path()
        ..moveTo(top.dx, top.dy)
        ..lineTo(foot - size.width * 0.14, size.height)
        ..lineTo(foot + size.width * 0.14, size.height)
        ..close();
      canvas.drawPath(
          beam,
          Paint()
            ..blendMode = BlendMode.plus
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, size.width * 0.02)
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [tone(i * 40, 0.65, 0.40), tone(i * 40, 0.5, 0)],
            ).createShader(rect));
    }
    // Luzes da plateia, fora de foco.
    for (var i = 0; i < 26; i++) {
      final radius = size.height * (0.012 + random.nextDouble() * 0.05);
      canvas.drawCircle(
          Offset(random.nextDouble() * size.width,
              size.height * (0.45 + random.nextDouble() * 0.55)),
          radius,
          Paint()
            ..blendMode = BlendMode.plus
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * 0.4)
            ..color = tone(random.nextDouble() * 80 - 20, 0.6, 0.35));
    }
  }

  @override
  bool shouldRepaint(_StagePainter old) => old.seed != seed;
}

/// Capa em tela cheia com sombra para o texto ficar legível.
class Backdrop extends StatelessWidget {
  const Backdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          child,
          const DecoratedBox(
              decoration: BoxDecoration(
                  gradient: LinearGradient(
                      colors: [Color(0xF20B0910), Color(0x990B0910), Color(0x000B0910)],
                      stops: [0, 0.45, 0.8]))),
          const DecoratedBox(
              decoration: BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xAA0B0910), Color(0x000B0910), Color(0xFF0B0910)],
                      stops: [0, 0.45, 1]))),
        ],
      );
}
