import 'dart:math';

import 'package:flutter/material.dart';

const _seconds = 6.0;
const _life = 1.7;
const _rise = 0.35;

/// Fogos de artifício por cima da tela, uma vez só, na cor da nota.
class Fireworks extends StatefulWidget {
  const Fireworks({super.key, required this.color});

  final Color color;

  @override
  State<Fireworks> createState() => _FireworksState();
}

class _FireworksState extends State<Fireworks> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
      vsync: this, duration: Duration(milliseconds: (_seconds * 1000).round()))
    ..forward();
  late final _bursts = _createBursts(widget.color);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: _FireworksPainter(_controller, _bursts),
          ),
        ),
      );
}

typedef _Spark = ({double angle, double speed, double size});
typedef _Burst = ({double start, Offset center, Color color, List<_Spark> sparks});

List<_Burst> _createBursts(Color main) {
  final random = Random();
  final colors = [main, const Color(0xFFFFD23F), main, const Color(0xFFFF2E88), main,
    const Color(0xFF00E5FF)];
  // Posições em fração da tela, mais nas laterais para não tampar a nota.
  const centers = [
    Offset(0.18, 0.30), Offset(0.82, 0.26), Offset(0.50, 0.16),
    Offset(0.10, 0.58), Offset(0.90, 0.55), Offset(0.30, 0.18),
    Offset(0.70, 0.20), Offset(0.22, 0.45), Offset(0.78, 0.42),
    Offset(0.14, 0.22), Offset(0.86, 0.20), Offset(0.50, 0.12),
  ];
  return [
    for (var i = 0; i < centers.length; i++)
      (
        start: i < 3 ? i * 0.08 : 0.3 + i * 0.32,
        center: centers[i],
        color: colors[i % colors.length],
        sparks: [
          for (var p = 0; p < 90; p++)
            (
              angle: random.nextDouble() * 2 * pi,
              speed: 0.35 + 0.65 * sqrt(random.nextDouble()),
              size: 1.5 + random.nextDouble() * 2.5,
            )
        ],
      )
  ];
}

class _FireworksPainter extends CustomPainter {
  _FireworksPainter(this.animation, this.bursts) : super(repaint: animation);

  final Animation<double> animation;
  final List<_Burst> bursts;

  @override
  void paint(Canvas canvas, Size size) {
    final now = animation.value * _seconds;
    for (final burst in bursts) {
      final t = now - burst.start;
      final center = Offset(burst.center.dx * size.width, burst.center.dy * size.height);
      if (t < 0) {
        // Foguete subindo antes de explodir.
        if (t > -_rise) {
          final k = 1 + t / _rise;
          final head = Offset(center.dx, size.height + (center.dy - size.height) * k);
          canvas.drawLine(
              head,
              head + Offset(0, size.height * 0.07),
              Paint()
                ..strokeWidth = 3
                ..strokeCap = StrokeCap.round
                ..color = burst.color.withValues(alpha: 0.8));
        }
        continue;
      }
      if (t > _life) continue;
      final fade = 1 - t / _life;
      final radius = size.height * 0.30;
      // Clarão no instante da explosão.
      if (t < 0.25) {
        canvas.drawCircle(
            center,
            radius * 0.5,
            Paint()
              ..blendMode = BlendMode.plus
              ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * 0.25)
              ..color = burst.color.withValues(alpha: 0.5 * (1 - t / 0.25)));
      }
      for (final s in burst.sparks) {
        Offset at(double time) =>
            center +
            Offset(cos(s.angle), sin(s.angle)) * (radius * s.speed * (1 - exp(-3.2 * time))) +
            Offset(0, size.height * 0.07 * time * time);
        canvas.drawLine(
            at(max(0, t - 0.09)),
            at(t),
            Paint()
              ..blendMode = BlendMode.plus
              ..strokeWidth = s.size
              ..strokeCap = StrokeCap.round
              ..color = Color.lerp(burst.color, Colors.white, max(0, 0.7 - t * 1.6))!
                  .withValues(alpha: fade));
      }
    }
  }

  @override
  bool shouldRepaint(_FireworksPainter old) => false;
}
