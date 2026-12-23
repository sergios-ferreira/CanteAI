import 'package:flutter/material.dart';

import '../db.dart';
import '../sing.dart';
import 'picker.dart';

/// Modos com placar: Single Player (uma pessoa e uma fila) e Multiplayer (rodadas).
class PartyScreen extends StatefulWidget {
  const PartyScreen({super.key});

  @override
  State<PartyScreen> createState() => _PartyScreenState();
}

class _PartyScreenState extends State<PartyScreen> {
  final _name = TextEditingController();
  String _mode = 'multi';
  DbRow? _session;
  List<DbRow> _singers = [];
  List<DbRow> _queue = [];
  List<DbRow> _ranking = [];
  List<DbRow> _songs = [];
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
    final singers = await db.singers(id);
    final queue = mode == 'single' && singers.isNotEmpty
        ? await db.queue(singers.last['id'] as int)
        : <DbRow>[];
    final ranking = mode == 'multi' ? await db.ranking(id) : <DbRow>[];
    final songs = mode == 'single' && singers.isNotEmpty
        ? await db.songRanking(singers.last['id'] as int)
        : <DbRow>[];
    final next = await db.nextSinger(id, session['round'] as int);
    // Ignora a resposta se o modo mudou enquanto carregava.
    if (!mounted || mode != _mode) return;
    setState(() {
      _session = session;
      _singers = singers;
      _queue = queue;
      _ranking = ranking;
      _songs = songs;
      _next = next;
    });
  }

  Future<void> _addSinger() async {
    final session = _session;
    if (session == null || _name.text.trim().isEmpty) return;
    // No solo existe só um cantor por vez.
    if (_solo) {
      for (final s in _singers) {
        await Db.instance.removeSinger(s['id'] as int);
      }
    }
    await Db.instance.addSinger(session['id'] as int, _name.text);
    _name.clear();
    await _load();
  }

  Future<void> _singTurn() async {
    final singer = _next!;
    final round = _session!['round'] as int;
    final video = await pickSong(context, title: '${singer['name']}, escolha sua música');
    if (video == null || !mounted) return;
    await sing(context, video,
        singer: singer['name'] as String,
        onScore: (score) => Db.instance
            .addScore(singer['id'] as int, video['id'] as int, round, score));
    await _load();
  }

  Future<void> _nextRound() async {
    await Db.instance.nextRound(_session!['id'] as int);
    await _load();
  }

  Future<void> _addToQueue() async {
    final singerId = _singers.last['id'] as int;
    final video = await pickSong(context, title: 'Adicionar à fila');
    if (video == null) return;
    await Db.instance.enqueue(singerId, video['id'] as int);
    await _load();
  }

  Future<void> _singQueued() async {
    final item = _queue.first;
    await sing(context, item,
        singer: _singers.last['name'] as String,
        onScore: (score) => Db.instance.scoreQueued(item['queue_id'] as int, score));
    await _load();
  }

  Future<void> _reset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_solo
            ? 'Zerar a pontuação de ${_singers.last['name']}?'
            : 'Zerar a pontuação da noite?'),
        content: Text(_solo
            ? 'As notas e a fila desta pessoa são apagadas.'
            : 'As notas e rodadas do Multiplayer são apagadas. Os nomes continuam.'),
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
    final round = _session?['round'] as int? ?? 1;
    return [
      _heading('Rodada $round'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final s in _singers)
            InputChip(
              label: Text(s['name'] as String, style: const TextStyle(fontSize: 18)),
              onDeleted: () async {
                await Db.instance.removeSinger(s['id'] as int);
                await _load();
              },
              deleteButtonTooltipMessage: 'Tirar da rodada',
            ),
        ],
      ),
      if (_singers.isEmpty)
        const Text('Cadastre quem vai cantar.')
      else if (_next != null)
        _bigButton('Vez de ${_next!['name']}: escolher música', _singTurn)
      else
        _bigButton('Rodada $round fechada. Começar a ${round + 1}', _nextRound),
    ];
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
        for (var i = 0; i < _songs.length; i++)
          ListTile(
            leading: CircleAvatar(child: Text('${i + 1}')),
            title: Text(_songs[i]['title'] as String, style: const TextStyle(fontSize: 20)),
            trailing: Text('${_songs[i]['score']}',
                style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
          ),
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
        _heading('Placar da noite'),
        if (_ranking.isEmpty) const Text('Ninguém cantou ainda.'),
        for (var i = 0; i < _ranking.length; i++)
          ListTile(
            leading: CircleAvatar(child: Text('${i + 1}')),
            title: Text(_ranking[i]['name'] as String, style: const TextStyle(fontSize: 24)),
            subtitle: Text('${_ranking[i]['songs']} música(s)'),
            trailing: Text((_ranking[i]['average'] as num).toStringAsFixed(1),
                style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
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
    return Scaffold(
      appBar: AppBar(title: const Text('Placar')),
      body: Row(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'single', label: Text('Single Player'), icon: Icon(Icons.person)),
                    ButtonSegment(value: 'multi', label: Text('Multiplayer'), icon: Icon(Icons.groups)),
                  ],
                  selected: {_mode},
                  onSelectionChanged: (v) {
                    setState(() {
                      _mode = v.first;
                      _session = null;
                      _singers = [];
                      _queue = [];
                      _ranking = [];
                      _songs = [];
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
    );
  }
}
