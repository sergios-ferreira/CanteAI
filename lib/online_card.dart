import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'db.dart';
import 'online.dart';
import 'screens/player.dart';
import 'theme.dart';

/// Em Vários Cantores: abre a escolha pelo celular e acompanha quem terminou.
class OnlineCard extends StatefulWidget {
  const OnlineCard(
      {super.key, required this.sessionId, required this.rounds, required this.onStart});

  final int sessionId;
  final int rounds;
  /// Chamado depois que as músicas entraram no jogo.
  final Future<void> Function() onStart;

  @override
  State<OnlineCard> createState() => _OnlineCardState();
}

class _OnlineCardState extends State<OnlineCard> {
  final _online = Online();
  OnlineNight? _night;
  Timer? _timer;
  String? _message;
  bool _busy = false;
  // Vídeos novos já testados, e se há um teste em andamento.
  final _tested = <String>{};
  bool _testing = false;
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
      if (mounted && version == _version) {
        setState(() => _show(night));
        _test();
      }
    } catch (_) {
      // Sem internet por um instante: tenta de novo no próximo ciclo.
    }
  }

  /// Testa os vídeos vindos do YouTube enquanto os outros ainda escolhem.
  Future<void> _test() async {
    final night = _night;
    if (night == null || _testing) return;
    final known = {for (final v in await Db.instance.videos()) v['youtube_id'] as String};
    final pending = [
      for (final person in night.people)
        for (final id in person.songs.values)
          if (!known.contains(id) && !_tested.contains(id)) id
    ];
    if (pending.isEmpty || _testing || !mounted) return;
    setState(() => _testing = true);
    final id = pending.first;
    try {
      if (await checkVideo(id) == false && await youtubeWorks()) {
        await _online.reject([id]);
      }
      _tested.add(id);
    } catch (_) {
      // A VPS não recebeu o aviso: testa de novo no próximo ciclo.
    }
    if (mounted) setState(() => _testing = false);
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

  Future<void> _open() => _run(() async {
        final categories = await Db.instance.categories();
        _show(await _online.open(
            widget.rounds, [for (final c in categories) c['name'] as String]));
      });

  Future<void> _cancel() => _run(() async {
        await _online.close();
        _show(null);
      });

  /// Fecha a escolha e começa. Quem não completou fica de fora, com aviso antes.
  Future<void> _start() async {
    final night = _night!;
    final out = [for (final p in night.people) if (!p.ready) p.name];
    if (out.isNotEmpty) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Começar mesmo assim?'),
          content: Text('Ainda não terminaram e vão ficar de fora: ${out.join(', ')}.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Esperar')),
            FilledButton(
                onPressed: () => Navigator.pop(context, true), child: const Text('Começar')),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    var added = 0;
    await _run(() async {
      // Pega a última versão antes de fechar.
      final last = await _online.current();
      if (last == null) throw Exception('Essa rodada já foi encerrada.');
      final fresh = <List<String>>[];
      added = await importNight(Db.instance, widget.sessionId, last, added: fresh.add);
      try {
        await _online.share(fresh);
      } catch (_) {
        // As músicas já estão no app; o celular só não as mostra como do app.
      }
      await _online.close();
      _show(null);
      _message = '$added música(s) entraram no jogo.';
    });
    if (added > 0 && mounted) await widget.onStart();
  }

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
                label: Text('Criar rodada pelo celular (${widget.rounds} músicas por pessoa)'),
              )
            else ...[
              Text('Rodada ${night.code}: ${night.rounds} música(s) por pessoa',
                  style: const TextStyle(fontSize: 16, color: AppColors.muted)),
              Text(
                  night.allReady
                      ? 'Todo mundo terminou. Pode iniciar!'
                      : night.people.isEmpty
                          ? 'Aguardando os participantes...'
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
                  subtitle: person.refused.isEmpty
                      ? null
                      : Text('Vídeo não funciona, precisa trocar: ${person.refused.join(', ')}',
                          style: const TextStyle(color: AppColors.neon)),
                  trailing: Text(
                      person.ready ? '${person.songs.length} música(s)' : 'escolhendo...'),
                ),
              if (_testing) const Text('Testando os vídeos novos...'),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                children: [
                  TextButton(
                      onPressed: _busy ? null : _cancel,
                      child: const Text('Cancelar')),
                  FilledButton.icon(
                      onPressed: _busy || _testing || night.readyCount == 0 ? null : _start,
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Iniciar karaokê')),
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
