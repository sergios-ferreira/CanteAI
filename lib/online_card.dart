import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'db.dart';
import 'online.dart';
import 'theme.dart';

/// Em Vários Cantores: abre a escolha pelo celular e acompanha quem terminou.
class OnlineCard extends StatefulWidget {
  const OnlineCard(
      {super.key, required this.sessionId, required this.rounds, required this.onImported});

  final int sessionId;
  final int rounds;
  final Future<void> Function() onImported;

  @override
  State<OnlineCard> createState() => _OnlineCardState();
}

class _OnlineCardState extends State<OnlineCard> {
  final _online = Online();
  OnlineNight? _night;
  Timer? _timer;
  String? _message;
  bool _busy = false;
  // Muda a cada abrir ou fechar: respostas pedidas antes são ignoradas.
  int _version = 0;

  @override
  void initState() {
    super.initState();
    // Se o app foi fechado com a rodada aberta, ela volta a aparecer.
    _refresh();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _show(OnlineNight? night) {
    _night = night;
    if (night == null) {
      _timer?.cancel();
      _timer = null;
    } else {
      _timer ??= Timer.periodic(const Duration(seconds: 4), (_) => _refresh());
    }
  }

  Future<void> _refresh() async {
    final version = _version;
    try {
      final night = await _online.current();
      if (mounted && version == _version) setState(() => _show(night));
    } catch (_) {
      // Sem internet por um instante: tenta de novo no próximo ciclo.
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _message = null;
      _version++;
    });
    try {
      await action();
    } catch (e) {
      final text = e.toString();
      _message = text.startsWith('Exception: ')
          ? text.substring('Exception: '.length)
          : 'Não consegui falar com a VPS. Confira a internet.';
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _open() => _run(() async => _show(await _online.open(widget.rounds)));

  Future<void> _finish({required bool bring}) => _run(() async {
        // Pega a última versão antes de fechar.
        final night = bring ? await _online.current() : null;
        await _online.close();
        _show(null);
        if (night != null) {
          final added = await importNight(Db.instance, widget.sessionId, night);
          _message = '$added música(s) entraram no jogo.';
          await widget.onImported();
        }
      });

  @override
  Widget build(BuildContext context) {
    final night = _night;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (night == null)
              OutlinedButton.icon(
                onPressed: _busy ? null : _open,
                icon: const Icon(Icons.qr_code_2),
                label: Text('Abrir escolha pelo celular (${widget.rounds} rodadas)'),
              )
            else ...[
              Text(
                  night.allReady
                      ? 'Todo mundo terminou!'
                      : night.people.isEmpty
                          ? 'Esperando o pessoal entrar...'
                          : '${night.readyCount} de ${night.people.length} terminaram',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Center(
                child: Container(
                  color: Colors.white,
                  child: QrImageView(data: _online.url, size: 180),
                ),
              ),
              for (final person in night.people)
                ListTile(
                  dense: true,
                  leading: Icon(person.ready ? Icons.check_circle : Icons.hourglass_top,
                      color: person.ready ? AppColors.cyan : AppColors.muted),
                  title: Text(person.name, style: const TextStyle(fontSize: 18)),
                  trailing: Text(
                      person.ready ? '${person.songs.length} música(s)' : 'escolhendo...'),
                ),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                children: [
                  TextButton(
                      onPressed: _busy ? null : () => _finish(bring: false),
                      child: const Text('Cancelar')),
                  FilledButton(
                      onPressed:
                          _busy || night.readyCount == 0 ? null : () => _finish(bring: true),
                      child: const Text('Fechar e trazer para o jogo')),
                ],
              ),
            ],
            if (_message != null)
              Padding(padding: const EdgeInsets.only(top: 8), child: Text(_message!)),
          ],
        ),
      ),
    );
  }
}
