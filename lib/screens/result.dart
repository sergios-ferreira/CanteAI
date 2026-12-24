import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../scaled.dart';
import '../covers.dart';
import '../db.dart';
import '../fireworks.dart';
import '../reactions.dart';
import '../score.dart';
import '../theme.dart';

class ResultScreen extends StatefulWidget {
  /// [score] fixa a nota (usado nos testes); sem ele, é sorteada.
  const ResultScreen({super.key, this.score, this.singer, this.note});

  final int? score;

  /// Nome de quem cantou, nos modos com placar.
  final String? singer;

  /// Posição no ranking, com Vários Cantores.
  final String? note;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  late final _score = widget.score ?? Random().nextInt(101);
  final _audio = AudioPlayer();
  String _phrase = '';

  /// A contagem chegou na nota final.
  bool _landed = false;

  @override
  void initState() {
    super.initState();
    _reveal();
  }

  Future<void> _reveal() async {
    final band = Band.of(_score);
    final phrases = await Db.instance.phrases(band);
    if (!mounted) return;
    if (phrases.isNotEmpty) {
      setState(() => _phrase = phrases[Random().nextInt(phrases.length)]['text'] as String);
    }
    try {
      await _audio.play(AssetSource(band.sound));
    } catch (e) {
      debugPrint('Sem áudio: $e');
    }
  }

  @override
  void dispose() {
    _audio.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = switch (Band.of(_score)) {
      Band.high => const Color(0xFF39FF88),
      Band.mid => const Color(0xFFFFD23F),
      Band.low => const Color(0xFFFF4D4D),
    };
    return Scaled(child: Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Palco escurecido atrás da nota.
          StageArt(seed: Band.of(_score).index, mic: false),
          const ColoredBox(color: Color(0x88000000)),
          // Nota muito boa (80 ou mais): fogos.
          if (_landed && Band.of(_score) == Band.high) Fireworks(color: color),
          if (_landed && Band.of(_score) == Band.mid) const DudFirework(),
          if (_landed && Band.of(_score) == Band.low) const Tomatoes(),
          Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.singer != null)
                Text(widget.singer!,
                    style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold)),
              Shake(
                active: _landed && Band.of(_score) == Band.low,
                child: TweenAnimationBuilder<int>(
                tween: IntTween(begin: 0, end: _score),
                duration: const Duration(seconds: 2),
                onEnd: () => setState(() => _landed = true),
                builder: (_, value, __) => Text('$value',
                    style: TextStyle(
                        fontFamily: displayFont,
                        fontSize: 200,
                        fontWeight: FontWeight.w800,
                        color: color,
                        shadows: [Shadow(color: color, blurRadius: 40)])),
              ),
              ),
              Text(_phrase, textAlign: TextAlign.center, style: const TextStyle(fontSize: 40)),
              if (widget.note != null)
                Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: Text(widget.note!,
                      style: const TextStyle(fontSize: 32, color: Color(0xFF00E5FF))),
                ),
              const SizedBox(height: 48),
              FilledButton(
                autofocus: true,
                onPressed: () => Navigator.pop(context),
                child: Text(widget.singer == null ? 'Próxima música' : 'Continuar',
                    style: const TextStyle(fontSize: 22)),
              ),
            ],
          ),
        ),
      ),
        ],
      ),
    ));
  }
}
