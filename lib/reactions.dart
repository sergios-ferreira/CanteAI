import 'dart:math';

import 'package:flutter/material.dart';

/// Anima um desenho uma única vez, por cima da tela e sem pegar cliques.
class _Once extends StatefulWidget {
  const _Once({required this.duration, required this.painter});

  final Duration duration;
  final CustomPainter Function(Animation<double> animation) painter;

  @override
  State<_Once> createState() => _OnceState();
}

class _OnceState extends State<_Once> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: widget.duration)..forward();
  late final _painter = widget.painter(_controller);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: RepaintBoundary(child: CustomPaint(size: Size.infinite, painter: _painter)),
      );
}

/// Nota média: chuva curta de confete.
class Confetti extends StatelessWidget {
  const Confetti({super.key});

  @override
  Widget build(BuildContext context) => _Once(
      duration: const Duration(seconds: 4), painter: (a) => _ConfettiPainter(a));
}

typedef _Paper = ({
  double x,
  double delay,
  double speed,
  double sway,
  double spin,
  Color color
});

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.animation) : super(repaint: animation);

  final Animation<double> animation;

  static const _colors = [
    Color(0xFFFFD23F),
    Color(0xFFFF2E88),
    Color(0xFF00E5FF),
    Color(0xFFF6F2FA),
  ];

  final List<_Paper> _papers = () {
    final r = Random();
    return [
      for (var i = 0; i < 110; i++)
        (
          x: r.nextDouble(),
          delay: r.nextDouble() * 1.2,
          speed: 0.38 + r.nextDouble() * 0.3,
          sway: r.nextDouble() * 2 * pi,
          spin: 3 + r.nextDouble() * 6,
          color: _colors[i % _colors.length],
        )
    ];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final now = animation.value * 4;
    // Some aos poucos no último segundo.
    final alpha = (4 - now).clamp(0.0, 1.0);
    for (final p in _papers) {
      final t = now - p.delay;
      if (t < 0) continue;
      final y = -0.05 + t * p.speed;
      canvas.save();
      canvas.translate(
          p.x * size.width + sin(t * 3 + p.sway) * 18, y * size.height);
      canvas.rotate(t * p.spin * 0.4 + p.sway);
      canvas.drawRect(
          Rect.fromCenter(center: Offset.zero, width: 12, height: 7 * cos(t * p.spin).abs() + 1),
          Paint()..color = p.color.withValues(alpha: alpha));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => false;
}

/// Nota baixa: tomates voam, se espatifam e escorrem.
class Tomatoes extends StatelessWidget {
  const Tomatoes({super.key});

  @override
  Widget build(BuildContext context) => _Once(
      duration: const Duration(seconds: 5), painter: (a) => _TomatoPainter(a));
}

typedef _Drop = ({double angle, double distance, double radius});

class _TomatoPainter extends CustomPainter {
  _TomatoPainter(this.animation) : super(repaint: animation);

  final Animation<double> animation;

  static const _red = Color(0xFFD7261E);
  static const _darkRed = Color(0xFFA5140F);
  static const _flight = 0.45;

  // Alvos em fração da tela, em volta da nota para ela continuar legível.
  static const _targets = [
    Offset(0.20, 0.28), Offset(0.79, 0.36), Offset(0.30, 0.74),
    Offset(0.87, 0.70), Offset(0.66, 0.14), Offset(0.10, 0.60),
    Offset(0.72, 0.82),
  ];

  final List<List<_Drop>> _splats = () {
    final r = Random();
    return [
      for (var i = 0; i < _targets.length; i++)
        [
          for (var d = 0; d < 22; d++)
            (
              angle: r.nextDouble() * 2 * pi,
              distance: 0.6 + r.nextDouble() * 1.1,
              radius: 0.08 + r.nextDouble() * 0.28,
            )
        ]
    ];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final now = animation.value * 5;
    final base = size.height * 0.065;
    for (var i = 0; i < _targets.length; i++) {
      final t = now - i * 0.28;
      if (t < 0) continue;
      final target = Offset(_targets[i].dx * size.width, _targets[i].dy * size.height);
      if (t < _flight) {
        // Voando da plateia, diminuindo como quem se afasta.
        final k = t / _flight;
        final from = Offset(size.width * (i.isEven ? 0.35 : 0.65), size.height * 1.1);
        final at = Offset.lerp(from, target, k)! - Offset(0, sin(k * pi) * size.height * 0.15);
        final radius = base * (1.8 - k);
        canvas.drawCircle(at, radius, Paint()..color = _red);
        canvas.drawCircle(at - Offset(radius * 0.3, radius * 0.3), radius * 0.22,
            Paint()..color = const Color(0x66FFFFFF));
        // Cabinho.
        canvas.drawCircle(at - Offset(0, radius * 0.9), radius * 0.2,
            Paint()..color = const Color(0xFF3E8E2F));
        continue;
      }
      final since = t - _flight;
      final spread = (since / 0.12).clamp(0.0, 1.0);
      final paint = Paint()..color = _red.withValues(alpha: 0.92);
      canvas.drawCircle(target, base * (0.8 + 0.5 * spread), paint);
      for (final d in _splats[i]) {
        canvas.drawCircle(
            target + Offset(cos(d.angle), sin(d.angle)) * (base * d.distance * spread),
            base * d.radius,
            paint);
      }
      canvas.drawCircle(target, base * 0.6, Paint()..color = _darkRed);
      // Escorrendo.
      for (final (j, dx) in [-0.6, 0.1, 0.7].indexed) {
        final length = base * (1 + j % 2) * 1.6 * (1 - exp(-since * 0.8));
        final start = target + Offset(base * dx, base * 0.5);
        final end = start + Offset(0, length);
        canvas.drawLine(
            start,
            end,
            paint
              ..strokeWidth = base * 0.22
              ..strokeCap = StrokeCap.round);
        canvas.drawCircle(end, base * 0.15, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_TomatoPainter old) => false;
}

/// Treme uma vez quando [active] passa a ser verdadeiro.
class Shake extends StatelessWidget {
  const Shake({super.key, required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: active ? 1 : 0),
        duration: const Duration(milliseconds: 1400),
        child: child,
        builder: (_, t, child) => Transform.translate(
            offset: Offset(sin(t * 60) * 16 * (1 - t), 0), child: child),
      );
}
