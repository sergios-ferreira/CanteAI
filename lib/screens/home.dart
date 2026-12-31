import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../covers.dart';
import '../db.dart';
import '../game_mode.dart';
import '../scaled.dart';
import '../sing.dart';
import '../song_queue.dart';
import '../theme.dart';
import '../turn.dart';
import '../license_dialog.dart';
import '../update_button.dart';
import '../video_card.dart';
import 'manage.dart';
import 'party.dart';
import 'picker.dart';
import 'queue.dart';
import 'song_list.dart';

/// Menu no topo, destaque em tela cheia e uma fileira por categoria.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scroll = ScrollController();
  List<DbRow> _categories = [];
  List<DbRow> _videos = [];
  List<DbRow> _ranking = [];
  DbRow? _next;
  int _sessionId = 0;
  int _totalRounds = 3;

  /// Aba do menu: o conteúdo troca embaixo da barra, sem abrir outra tela.
  int _tab = 0;

  /// Música que o usuário clicou. Enquanto houver uma, o destaque não troca.
  DbRow? _selected;

  /// Sugestão do destaque, sorteada entre as últimas adicionadas.
  DbRow? _featured;
  final _random = Random();
  late final Timer _rotation;

  @override
  void initState() {
    super.initState();
    _load();
    _rotation = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_selected == null && mounted) setState(() => _featured = _draw(_videos));
    });
  }

  List<DbRow> _recent(List<DbRow> videos) =>
      ([...videos]..sort((a, b) => (b['id'] as int).compareTo(a['id'] as int))).take(10).toList();

  /// Sorteia uma das últimas, sem repetir a que já está na tela.
  DbRow? _draw(List<DbRow> videos) {
    final options = _recent(videos).where((v) => v['id'] != _featured?['id']).toList();
    if (options.isEmpty) return videos.firstOrNull;
    return options[_random.nextInt(options.length)];
  }

  @override
  void dispose() {
    _rotation.cancel();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final db = Db.instance;
    final categories = await db.categories();
    final videos = await db.videos(playable: true);
    final session = await db.session('multi');
    final id = session['id'] as int;
    final total = session['total_rounds'] as int;
    final ranking = await db.ranking(id);
    var next = await db.nextTurn(id);
    // Mesma regra do placar: só dá play depois que todos escolheram.
    for (final singer in await db.singers(id)) {
      if ((await db.missingRounds(id, singer['id'] as int, total)).isNotEmpty) next = null;
    }
    // Placar e rodadas só existem com vários cantores.
    final group = gameMode == 'multi';
    if (!group) next = null;
    if (!mounted) return;
    setState(() {
      _categories = categories;
      _videos = videos;
      // Músicas podem ter sido editadas ou apagadas em Gerenciar.
      DbRow? same(DbRow? old) => videos.where((v) => v['id'] == old?['id']).firstOrNull;
      _selected = same(_selected);
      _featured = same(_featured) ?? _draw(videos);
      _ranking = group ? ranking : [];
      _next = next;
      _sessionId = id;
      _totalRounds = total;
    });
  }

  Future<void> _show(int tab) async {
    setState(() {
      _tab = tab;
      if (tab == 0) _selected = null;
    });
    // As outras abas mudam músicas e placar, então recarrega na volta.
    if (tab == 0) await _load();
  }

  String _categoryName(Object? id) =>
      _categories.where((c) => c['id'] == id).firstOrNull?['name'] as String? ?? '';

  /// Mostra a música no destaque, sem abrir outra tela.
  void _select(DbRow video) {
    setState(() {
      _tab = 0;
      _selected = video;
    });
    if (_scroll.hasClients) {
      _scroll.animateTo(0,
          duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
  }

  Future<void> _search() async {
    final video = await pickSong(context, queue: commonQueue);
    if (video != null && mounted) _select(video);
  }

  Future<void> _openCategory(DbRow category) async {
    final video = await pickSong(context,
        title: category['name'] as String, categoryId: category['id'], queue: commonQueue);
    if (video != null && mounted) _select(video);
  }

  Widget _navItem(String label, VoidCallback onTap, {bool selected = false}) => TextButton(
        onPressed: onTap,
        style: navStyle(selected: selected),
        child: Text(label),
      );

  void _goHome() {
    _show(0);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  static const double _barHeight = 72;

  Widget _topBar() => Container(
        height: _barHeight,
        padding: const EdgeInsets.fromLTRB(48, 0, 36, 10),
        decoration: const BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                // Semitransparente: o fundo aparece por trás e o texto continua legível.
                colors: [Color(0xE60B0910), Color(0x990B0910), Color(0x000B0910)],
                stops: [0, 0.65, 1])),
        child: Row(
          children: [
            InkWell(
              onTap: _goHome,
              borderRadius: BorderRadius.circular(8),
              child: Row(children: [
                Image.asset('assets/icone/logo.png', width: 44, height: 44),
                const SizedBox(width: 8),
                const Text('CanteAí',
                    style: TextStyle(
                        fontFamily: displayFont,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: AppColors.neon)),
              ]),
            ),
            const SizedBox(width: 32),
            _navItem('Início', _goHome, selected: _tab == 0),
            _navItem('Fila', () => _show(1), selected: _tab == 1),
            _navItem('Placar', () => _show(2), selected: _tab == 2),
            _navItem('QR Code Músicas', () => _show(4), selected: _tab == 4),
            const Spacer(),
            const ActivateButton(),
            const UpdateButton(),
            const SizedBox(width: 8),
            TextButton.icon(
                onPressed: () => _show(3),
                style: navStyle(selected: _tab == 3),
                icon: const Icon(Icons.settings),
                label: const Text('Gerenciar')),
            const SizedBox(width: 8),
            IconButton(tooltip: 'Buscar', icon: const Icon(Icons.search), onPressed: _search),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final recent = _recent(_videos);
    return Scaled(
      child: Scaffold(
        body: Stack(
          children: [
            if (_tab != 0)
              Positioned.fill(
                top: _barHeight,
                child: switch (_tab) {
                  1 => const QueueScreen(),
                  2 => const PartyScreen(),
                  3 => const ManageScreen(),
                  _ => const SongListScreen(),
                },
              )
            else
              ListView(
              controller: _scroll,
              // Fileiras e capas já carregam antes de chegar na tela.
              scrollCacheExtent: ScrollCacheExtent.pixels(1500),
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                _hero(_selected ?? _next ?? _featured),
                if (recent.isNotEmpty)
                  VideoRow(
                      title: 'Recém adicionadas',
                      videos: recent,
                      onTap: _select),
                for (final c in _categories)
                  if (_videos.any((v) => v['category_id'] == c['id']))
                    VideoRow(
                        title: c['name'] as String,
                        videos: _videos.where((v) => v['category_id'] == c['id']).toList(),
                        onTap: _select,
                        onSeeAll: () => _openCategory(c)),
              ],
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 22,
              child: ListenableBuilder(
                listenable: _scroll,
                builder: (context, _) => ColoredBox(
                  color: _tab == 0 && _scroll.hasClients && _scroll.offset > 120
                      ? const Color(0xF70B0910)
                      : Colors.transparent,
                  child: _topBar(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// A música clicada; sem ela, a vez com Vários Cantores ou uma sugestão sorteada.
  Widget _hero(DbRow? video) {
    final next = _selected == null ? _next : null;
    return SizedBox(
      height: 500,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 600),
        layoutBuilder: (current, previous) =>
            Stack(fit: StackFit.expand, children: [...previous, if (current != null) current]),
        child: Backdrop(
          key: ValueKey(video?['id']),
          child: video == null
              ? const StageArt(seed: 0)
              : Cover(
                  videoId: video['youtube_id'] as String, seed: video['id'] as int, large: true),
        ),
      ).withContent(
        Padding(
          padding: const EdgeInsets.fromLTRB(48, 100, 48, 24),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: _heroText(video, next),
                ),
              ),
              if (_ranking.isNotEmpty) _scorePanel(),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _heroText(DbRow? video, DbRow? next) {
    Text title(String text) => Text(text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
            fontFamily: displayFont, fontSize: 64, height: 1.05, fontWeight: FontWeight.w800));
    Text line(String text) => Text(text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 22, color: AppColors.light));
    if (video == null) {
      return [
        title('Monte o seu repertório'),
        line('Cadastre a primeira música com um link do YouTube.'),
        const SizedBox(height: 20),
        FilledButton.icon(
            onPressed: () => _show(3),
            icon: const Icon(Icons.add),
            label: const Text('Cadastrar música')),
      ];
    }
    return [
      title(next != null ? next['singer'] as String : video['title'] as String),
      const SizedBox(height: 8),
      line(next != null
          ? 'Sua vez, rodada ${next['round']} de $_totalRounds: ${next['title']}'
          : [
              video['artist'],
              if (_selected != null) 'em ${_categoryName(video['category_id'])}',
            ].join(', ')),
      const SizedBox(height: 24),
      Row(
        children: [
          FilledButton.icon(
            style: FilledButton.styleFrom(
                backgroundColor: Colors.white, foregroundColor: AppColors.stage),
            onPressed: () async {
              if (next != null) {
                await playTurn(context, _sessionId, next);
              } else {
                final queued = songQueue.value.firstOrNull;
                await sing(context, video,
                    upNext: queued == null ? null : 'A seguir: ${queued['title']}');
                // Já cantou: o destaque volta a sortear.
                if (mounted) setState(() => _selected = null);
              }
              await _load();
            },
            icon: const Icon(Icons.play_arrow, size: 28),
            label: Text(next != null ? 'Dar play' : 'Cantar agora'),
          ),
          if (next == null) ...[
            const SizedBox(width: 12),
            OutlinedButton.icon(
                onPressed: () {
                  enqueueSong(video);
                  ScaffoldMessenger.of(context)
                      .showSnackBar(const SnackBar(content: Text('Adicionada à fila.')));
                },
                icon: const Icon(Icons.queue_music),
                label: const Text('Adicionar à fila')),
            if (_selected != null) ...[
              const SizedBox(width: 12),
              IconButton(
                  tooltip: 'Voltar ao destaque',
                  onPressed: () => setState(() => _selected = null),
                  icon: const Icon(Icons.close)),
            ],
          ],
        ],
      ),
    ];
  }

  Widget _scorePanel() => Container(
        width: 300,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xCC1A1426),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0x33FFFFFF)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Placar da noite',
                style: TextStyle(
                    fontFamily: displayFont, fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            for (var i = 0; i < _ranking.length && i < 3; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                        child: Text('${i + 1}º ${_ranking[i]['name']}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 19))),
                    Text((_ranking[i]['average'] as num).toStringAsFixed(1),
                        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
          ],
        ),
      );
}

extension on Widget {
  /// Coloca o conteúdo por cima do fundo.
  Widget withContent(Widget content) =>
      Stack(fit: StackFit.expand, children: [this, content]);
}
