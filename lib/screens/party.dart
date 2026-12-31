import 'package:flutter/material.dart';

import '../scaled.dart';
import '../db.dart';
import '../game_mode.dart';
import '../online_card.dart';
import '../ranking_table.dart';
import '../license.dart';
import '../license_dialog.dart';
import '../sing.dart';
import '../singer_name.dart';
import '../turn.dart';
import 'history.dart';
import 'picker.dart';
import 'round_summary.dart';

/// Modos com placar: Único Cantor (uma pessoa e uma fila) e Vários Cantores (rodadas).
class PartyScreen extends StatefulWidget {
  const PartyScreen({super.key});

  @override
  State<PartyScreen> createState() => _PartyScreenState();
}

class _PartyScreenState extends State<PartyScreen> {
  final _name = TextEditingController();
  String _mode = gameMode;
  DbRow? _session;
  List<DbRow> _singers = [];
  List<DbRow> _queue = [];
  List<DbRow> _ranking = [];
  List<DbRow> _songs = [];
  List<DbRow> _before = [];
  List<DbRow> _plan = [];
  Map<int, List<int>> _missing = {};
  int _round = 1;
  DbRow? _next;

  bool get _solo => _mode == 'single';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final mode = _mode;
    final db = Db.instance;
    final session = await db.session(mode);
    final id = session['id'] as int;
    var singers = await db.singers(id);
    // Sem ninguém no Único Cantor, entra quem registrou o programa.
    if (mode == 'single' && singers.every((s) => s['name'] == Db.unnamedSinger)) {
      final owner = await vipName();
      if (owner != null && owner.trim().isNotEmpty) {
        await db.setSoloSinger(owner);
        singers = await db.singers(id);
      }
    }
    final queue = mode == 'single' && singers.isNotEmpty
        ? await db.queue(singers.last['id'] as int)
        : <DbRow>[];
    final ranking = mode == 'multi' ? await db.ranking(id) : <DbRow>[];
    final songs = mode == 'single' && singers.isNotEmpty
        ? await db.songRanking(singers.last['id'] as int)
        : <DbRow>[];
    var before = <DbRow>[];
    var plan = <DbRow>[];
    final missing = <int, List<int>>{};
    var round = 1;
    DbRow? next;
    if (mode == 'multi') {
      final total = session['total_rounds'] as int;
      round = await db.currentRound(id);
      plan = await db.plan(id);
      before = await db.ranking(id, maxRound: round - 1);
      next = await db.nextTurn(id);
      for (final s in singers) {
        missing[s['id'] as int] = await db.missingRounds(id, s['id'] as int, total);
      }
    }
    // Ignora a resposta se o modo mudou enquanto carregava.
    if (!mounted || mode != _mode) return;
    setState(() {
      _session = session;
      _singers = singers;
      _queue = queue;
      _ranking = ranking;
      _songs = songs;
      _before = before;
      _plan = plan;
      _missing = missing;
      _round = round;
      _next = next;
    });
  }

  Future<void> _addSinger() async {
    final session = _session;
    if (session == null || _name.text.trim().isEmpty) return;
    if (!_solo && _singers.length >= demoSingers && !await isVip()) {
      if (mounted) await showDemoLimit(context, 'A demonstração aceita só $demoSingers cantor.');
      return;
    }
    // No solo existe só um cantor por vez.
    if (_solo) {
      // Notas de antes de digitar o nome passam para quem digitou.
      await Db.instance.claimSoloScores(session['id'] as int, _name.text);
      final wanted = _name.text.trim().toLowerCase();
      for (final s in await Db.instance.singers(session['id'] as int)) {
        if ((s['name'] as String).toLowerCase() == wanted) continue;
        await Db.instance.removeSinger(s['id'] as int);
      }
    }
    await Db.instance.addSinger(session['id'] as int, _name.text);
    _name.clear();
    await _load();
  }

  int get _totalRounds => _session?['total_rounds'] as int? ?? 3;

  /// A pessoa escolhe de uma vez as músicas das rodadas que faltam.
  Future<void> _pickSongs(DbRow singer) async {
    final id = singer['id'] as int;
    for (final round in _missing[id] ?? <int>[]) {
      if (!mounted) return;
      final video = await pickSong(context,
          title: '${singer['name']}: música da rodada $round de $_totalRounds');
      if (video == null) break;
      await Db.instance.pick(id, video['id'] as int, round);
    }
    await _load();
  }

  Future<void> _playTurn() async {
    await playTurn(context, _session!['id'] as int, _next!);
    await _load();
  }

  /// Depois de receber as escolhas do celular, já chama a primeira música.
  Future<void> _startNight() async {
    await _load();
    // Quem ficou sem música não segura os outros.
    if (mounted && _next != null) await _playTurn();
  }

  Future<void> _setRounds(int total) async {
    await Db.instance.setTotalRounds(_session!['id'] as int, total);
    await _load();
  }

  Future<void> _addToQueue() async {
    final singer = _singers.last;
    final id = singer['id'] as int;
    final db = Db.instance;
    await pickSong(
      context,
      title: 'Adicionar à fila de ${singer['name']}',
      keepOpen: true,
      queue: QueueTarget(
        videoIds: () async => {for (final v in await db.queue(id)) v['id'] as int},
        add: (video) => db.enqueue(id, video['id'] as int),
        remove: (video) async {
          final item =
              (await db.queue(id)).where((v) => v['id'] == video['id']).lastOrNull;
          if (item != null) await db.delete('performances', item['queue_id'] as int);
        },
      ),
    );
    await _load();
  }

  Future<void> _singQueued() async {
    final item = _queue.first;
    final last = _queue.length == 1;
    var sang = false;
    final name = await askSingerName(context);
    if (name == null) return;
    await Db.instance.setSoloSinger(name);
    await _load();
    if (!mounted) return;
    await sing(context, item, singer: name, onScore: (score) async {
      await Db.instance.scoreQueued(item['queue_id'] as int, score);
      sang = true;
      return null;
    });
    await _load();
    // Acabou a lista: mostra o ranking só da própria pessoa.
    if (sang && last && mounted) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Ranking de ${_singers.last['name']}'),
          content: SizedBox(
            width: 520,
            child: ListView(
              shrinkWrap: true,
              children: [for (var i = 0; i < _songs.length; i++) _songTile(i)],
            ),
          ),
          actions: [
            FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar')),
          ],
        ),
      );
    }
  }

  Widget _songTile(int i) => ListTile(
        leading: CircleAvatar(child: Text('${i + 1}')),
        title: Text(_songs[i]['title'] as String, style: const TextStyle(fontSize: 20)),
        subtitle: _songs[i]['sung_at'] == null
            ? null
            : Text(dateTimeText(_songs[i]['sung_at'] as String)),
        trailing: Text('${_songs[i]['score']}',
            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
      );

  Future<void> _reset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_solo
            ? 'Zerar a pontuação de ${_singers.last['name']}?'
            : 'Zerar a pontuação da noite?'),
        content: Text(_solo
            ? 'As notas e a fila desta pessoa são apagadas.'
            : 'As notas e rodadas de Vários Cantores são apagadas. Os nomes continuam.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Zerar')),
        ],
      ),
    );
    if (ok != true) return;
    if (_solo) {
      await Db.instance.resetSinger(_singers.last['id'] as int);
    } else {
      await Db.instance.resetScores(_session!['id'] as int);
    }
    await _load();
  }

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(text, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
      );

  Widget _bigButton(String label, VoidCallback? onPressed) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: FilledButton(
          onPressed: onPressed,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Text(label, style: const TextStyle(fontSize: 22)),
          ),
        ),
      );

  List<Widget> _groupControls() {
    final total = _totalRounds;
    final finished = _round > total;
    final waiting = [
      for (final s in _singers)
        if ((_missing[s['id']] ?? []).isNotEmpty) s['name'] as String
    ];
    // Não dá para ficar com menos rodadas do que as já cantadas.
    final minimum = _plan
        .where((p) => p['score'] != null)
        .fold<int>(1, (m, p) => (p['round'] as int) > m ? p['round'] as int : m);
    return [
      Row(
        children: [
          const Expanded(
              child: Text('Músicas por pessoa (rodadas)', style: TextStyle(fontSize: 18))),
          IconButton(
              icon: const Icon(Icons.remove),
              onPressed: _session != null && total > minimum ? () => _setRounds(total - 1) : null),
          Text('$total', style: const TextStyle(fontSize: 24)),
          IconButton(
              icon: const Icon(Icons.add),
              onPressed: _session != null && total < 10 ? () => _setRounds(total + 1) : null),
        ],
      ),
      _heading(finished ? 'Fim de jogo' : 'Rodada $_round de $total'),
      if (_singers.isEmpty)
        const Text('Cadastre quem vai cantar.')
      else if (finished)
        const Text('Aumente as rodadas ou zere a pontuação para jogar de novo.')
      else ...[
        if (waiting.isNotEmpty)
          Text('Falta escolher música: ${waiting.join(', ')}',
              style: const TextStyle(fontSize: 18)),
        if (_next != null)
          _bigButton('Dar play: ${_next!['singer']}, ${_next!['title']}', _playTurn),
      ],
      if (_session != null)
        OnlineCard(sessionId: _session!['id'] as int, rounds: total, onStart: _startNight),
      for (final s in _singers) _singerCard(s),
    ];
  }

  Widget _singerCard(DbRow singer) {
    final id = singer['id'] as int;
    final picks = _plan.where((p) => p['singer_id'] == id).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            ListTile(
              title: Text(singer['name'] as String, style: const TextStyle(fontSize: 22)),
              trailing: IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'Tirar do jogo',
                onPressed: () async {
                  await Db.instance.removeSinger(id);
                  await _load();
                },
              ),
            ),
            for (final p in picks)
              ListTile(
                dense: true,
                title: Text('Rodada ${p['round']}: ${p['title'] ?? 'música apagada'}'),
                trailing: p['score'] != null
                    ? Text('${p['score']}', style: const TextStyle(fontSize: 20))
                    : IconButton(
                        icon: const Icon(Icons.delete),
                        tooltip: 'Trocar música',
                        onPressed: () async {
                          await Db.instance.delete('performances', p['id'] as int);
                          await _load();
                        },
                      ),
              ),
            if ((_missing[id] ?? []).isNotEmpty)
              OutlinedButton(
                onPressed: () => _pickSongs(singer),
                child: Text('Escolher ${_missing[id]!.length} música(s)'),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _soloControls() {
    if (_singers.isEmpty) return [const Text('Digite o seu nome para começar.')];
    return [
      _heading('Fila de ${_singers.last['name']}'),
      if (_queue.isEmpty)
        Text(_songs.isEmpty
            ? 'Adicione as músicas que quiser cantar.'
            : 'Lista concluída! Veja o seu ranking ao lado.'),
      for (final v in _queue)
        ListTile(
          leading: const Icon(Icons.music_note),
          title: Text(v['title'] as String),
          subtitle: Text(v['artist'] as String),
          trailing: IconButton(
            icon: const Icon(Icons.delete),
            tooltip: 'Tirar da fila',
            onPressed: () async {
              await Db.instance.delete('performances', v['queue_id'] as int);
              await _load();
            },
          ),
        ),
      Wrap(
        spacing: 12,
        children: [
          _bigButton('Adicionar música', _addToQueue),
          _bigButton('Cantar a próxima', _queue.isEmpty ? null : _singQueued),
        ],
      ),
    ];
  }

  Widget _soloBoard() {
    final name = _singers.isEmpty ? null : _singers.last['name'];
    final total = _songs.fold<int>(0, (sum, s) => sum + (s['score'] as int));
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        _heading(name == null ? 'Meu ranking' : 'Ranking de $name'),
        if (_songs.isEmpty)
          const Text('Nenhuma música cantada ainda.')
        else
          Text('Média: ${(total / _songs.length).toStringAsFixed(1)} em ${_songs.length} música(s)',
              style: const TextStyle(fontSize: 20)),
        for (var i = 0; i < _songs.length; i++) _songTile(i),
        const SizedBox(height: 16),
        if (_songs.isNotEmpty)
          Align(
            child: OutlinedButton.icon(
              onPressed: _reset,
              icon: const Icon(Icons.restart_alt),
              label: const Text('Zerar minha pontuação'),
            ),
          ),
      ],
    );
  }

  Widget _scoreboard() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Row(
          children: [
            Expanded(child: _heading('Placar da noite')),
            if (_ranking.isNotEmpty)
              FilledButton.icon(
                onPressed: () => Navigator.of(context, rootNavigator: true).push(
                    MaterialPageRoute<void>(
                        builder: (_) =>
                            RoundSummaryScreen(sessionId: _session!['id'] as int))),
                icon: const Icon(Icons.fullscreen),
                label: const Text('Tela cheia'),
              ),
          ],
        ),
        RankingTable(
          ranking: _ranking,
          before: _before,
          plan: _plan,
          totalRounds: _totalRounds,
          currentRound: _round,
        ),
        const SizedBox(height: 16),
        Align(
          child: OutlinedButton.icon(
            onPressed: _session == null ? null : _reset,
            icon: const Icon(Icons.restart_alt),
            label: const Text('Resetar pontuação da noite'),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaled(child: Scaffold(
      appBar: AppBar(title: const Text('Placar'), actions: [
        TextButton.icon(
          onPressed: () => Navigator.push<void>(
              context, MaterialPageRoute(builder: (_) => const HistoryScreen())),
          icon: const Icon(Icons.history),
          label: const Text('Histórico por data'),
        ),
        const SizedBox(width: 16),
      ]),
      body: Row(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'single', label: Text('Único Cantor'), icon: Icon(Icons.person)),
                    ButtonSegment(value: 'multi', label: Text('Vários Cantores'), icon: Icon(Icons.groups)),
                  ],
                  selected: {_mode},
                  onSelectionChanged: (v) {
                    setState(() {
                      _mode = gameMode = v.first;
                      _session = null;
                      _singers = [];
                      _queue = [];
                      _ranking = [];
                      _songs = [];
                      _before = [];
                      _plan = [];
                      _missing = {};
                      _round = 1;
                      _next = null;
                    });
                    _load();
                  },
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _name,
                  onSubmitted: (_) => _addSinger(),
                  decoration: InputDecoration(
                    labelText: _solo ? 'Seu nome' : 'Nome de quem vai cantar',
                    suffixIcon: IconButton(
                        icon: const Icon(Icons.person_add),
                        tooltip: 'Adicionar',
                        onPressed: _addSinger),
                  ),
                ),
                const SizedBox(height: 8),
                ...(_solo ? _soloControls() : _groupControls()),
              ],
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(child: _solo ? _soloBoard() : _scoreboard()),
        ],
      ),
    ));
  }
}
