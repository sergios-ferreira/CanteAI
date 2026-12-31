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
  // Música que está sendo inserida agora, para mostrar na tela.
  String _inserting = '';
  // Vídeos que já estão no catálogo: o que não estiver é música nova.
  Set<String> _known = {};
  // Desde quando se espera a IA organizar as músicas novas.
  DateTime? _aiSince;

  /// Há música nova que a IA ainda não organizou? Espera no máximo 90 segundos.
  bool get _waitingAi {
    final pending = _night?.people.any((person) =>
            person.ready &&
            person.songs.values.any((id) => person.fresh[id]?.ai == 'pendente')) ??
        false;
    if (!pending) {
      _aiSince = null;
      return false;
    }
    final since = _aiSince ??= DateTime.now();
    return DateTime.now().difference(since) < const Duration(seconds: 90);
  }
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

  /// Nome da música vinda do YouTube, como vai aparecer no app.
  String _label(NewSong? song) =>
      song == null ? 'música nova' : '${song.title} • ${song.artist} (${song.category})';

  /// Testa os vídeos vindos do YouTube enquanto os outros ainda escolhem.
  Future<void> _test() async {
    if (_night == null || _testing) return;
    final known = {for (final v in await Db.instance.videos()) v['youtube_id'] as String};
    if (!mounted || _testing) return;
    setState(() => _known = known);
    final pending = {
      for (final person in _night?.people ?? const <OnlinePerson>[])
        for (final id in person.songs.values)
          if (!known.contains(id) && !_tested.contains(id)) id: person.fresh[id]
    };
    if (pending.isEmpty) return;
    var number = 0;
    for (final MapEntry(key: id, value: song) in pending.entries) {
      if (!mounted || _night == null) break;
      number++;
      setState(() {
        _testing = true;
        _inserting = 'Inserindo música $number de ${pending.length}: ${_label(song)}';
      });
      try {
        if (await checkVideo(id) == false && await youtubeWorks()) {
          await _online.reject([id]);
        }
        _tested.add(id);
      } catch (_) {
        // A VPS não recebeu o aviso: testa de novo no próximo ciclo.
      }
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
      _message = '$added música(s) entraram no jogo.'
          '${fresh.isEmpty ? '' : ' Inseridas no app: '
              '${[for (final song in fresh) '${song[1]} • ${song[2]} (${song[0]})'].join(', ')}.'}';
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
                  child: QrImageView(data: _online.roundUrl(night), size: 180),
                ),
              ),
              for (final person in night.people)
                ListTile(
                  dense: true,
                  leading: Icon(person.ready ? Icons.check_circle : Icons.hourglass_top,
                      color: person.ready ? AppColors.cyan : AppColors.muted),
                  title: Text(person.name, style: const TextStyle(fontSize: 18)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final id in person.songs.values)
                        if (!_known.contains(id) && person.fresh[id] != null)
                          Text(
                              switch (person.fresh[id]!.ai) {
                                'pendente' => 'Música nova: a IA está organizando...',
                                'falhou' => 'Música nova: ${_label(person.fresh[id])}. '
                                    'A IA não respondeu (${person.fresh[id]!.reason}).',
                                _ => 'Música nova: ${_label(person.fresh[id])}',
                              },
                              style: const TextStyle(color: AppColors.cyan)),
                      if (person.refused.isNotEmpty)
                        Text('Vídeo não funciona, precisa trocar: ${person.refused.join(', ')}',
                            style: const TextStyle(color: AppColors.neon)),
                    ],
                  ),
                  trailing: Text(
                      person.ready ? '${person.songs.length} música(s)' : 'escolhendo...'),
                ),
              if (_testing) ...[
                Text(_inserting,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                const LinearProgressIndicator(),
                const SizedBox(height: 6),
              ],
              if (!_testing && _waitingAi) ...[
                const Text('Organizando as músicas novas com a IA...'),
                const SizedBox(height: 6),
                const LinearProgressIndicator(),
              ],
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                      onPressed: _busy ? null : _cancel,
                      icon: const Icon(Icons.close),
                      label: const Text('Cancelar')),
                  FilledButton.icon(
                      onPressed: _busy || _testing || _waitingAi || night.readyCount == 0 ? null : _start,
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
