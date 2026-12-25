import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:webview_windows/webview_windows.dart';
import 'package:window_manager/window_manager.dart';

import '../db.dart';
import '../online.dart';
import '../theme.dart';

/// O YouTube recusa páginas sem origem (erro 153), então a página é servida
/// por um host virtual em vez de ser carregada como texto.
const _host = 'canteai.local';

const _page = '''
<!doctype html>
<meta charset="utf-8">
<meta name="referrer" content="strict-origin-when-cross-origin">
<style>html,body,#player{margin:0;width:100%;height:100%;background:#000;overflow:hidden}</style>
<div id="player"></div>
<script src="https://www.youtube.com/iframe_api"></script>
<script>
  const send = (m) => window.chrome.webview.postMessage(m);
  // O vídeo fica parado até o app terminar a contagem e chamar start().
  let ready = false, wanted = false;
  // Teste de vídeo novo: toca mudo, só para saber se o YouTube deixa.
  const teste = new URLSearchParams(location.search).has('teste');
  function start() {
    wanted = true;
    if (ready) window.player.playVideo();
  }
  function onYouTubeIframeAPIReady() {
    window.player = new YT.Player('player', {
      videoId: new URLSearchParams(location.search).get('v'),
      playerVars: {autoplay: 0, rel: 0, origin: location.origin},
      events: {
        onReady: () => {
          ready = true;
          send('ready');
          if (teste) { window.player.mute(); wanted = true; }
          if (wanted) window.player.playVideo();
        },
        onStateChange: (e) => {
          if (e.data === YT.PlayerState.PLAYING) send('playing');
          if (e.data === YT.PlayerState.ENDED) send('ended');
        },
        onError: (e) => send('error:' + e.data)
      }
    });
  }
</script>
''';

/// Grava a página do player onde o host virtual alcança.
Future<Directory> _playerFolder() async {
  final dir = Directory(p.join((await getApplicationSupportDirectory()).path, 'player'));
  await dir.create(recursive: true);
  await File(p.join(dir.path, 'player.html')).writeAsString(_page);
  return dir;
}

/// O YouTube recusa este vídeo dentro do app? [false] se recusou, [true] se
/// tocou, null se não deu para saber (sem internet, demora): aí ele não é barrado.
Future<bool?> checkVideo(String youtubeId) async {
  final controller = WebviewController();
  StreamSubscription<dynamic>? messages;
  try {
    final dir = await _playerFolder();
    // Sem limite, um player que não abre deixaria "Iniciar karaokê" travado.
    await controller.initialize().timeout(const Duration(seconds: 10));
    await controller.setPopupWindowPolicy(WebviewPopupWindowPolicy.deny);
    await controller.addVirtualHostNameMapping(
        _host, dir.path, WebviewHostResourceAccessKind.allow);
    final result = Completer<bool?>();
    messages = controller.webMessage.listen((message) {
      if (result.isCompleted) return;
      if (message == 'playing') result.complete(true);
      // 100: saiu do ar; 101 e 150: o dono não deixa tocar fora do YouTube.
      if (const ['error:100', 'error:101', 'error:150'].contains(message)) {
        result.complete(false);
      }
    });
    await controller.loadUrl('https://$_host/player.html?v=$youtubeId&teste=1');
    return await result.future.timeout(const Duration(seconds: 15), onTimeout: () => null);
  } catch (_) {
    return null;
  } finally {
    await messages?.cancel();
    await controller.dispose();
  }
}

// Músicas do catálogo que sabidamente tocam.
const _controls = ['-1n_rHGiypE'];

/// Só condena um vídeo se o YouTube estiver tocando os outros neste computador:
/// quando ele recusa tudo (bloqueio da rede, por exemplo), o problema não é o vídeo.
Future<bool> youtubeWorks() async {
  for (final id in _controls) {
    if (await checkVideo(id) == true) return true;
  }
  return false;
}

/// Como a música terminou: o vídeo chegou ao fim ou alguém encerrou antes.
enum SongEnd { finished, quit }

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key, required this.video, this.singer, this.upNext, this.leader});

  final DbRow video;

  /// Quem vai cantar agora, se houver.
  final String? singer;

  /// Textos da barra inferior.
  final String? upNext;
  final String? leader;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  final _controller = WebviewController();
  StreamSubscription<dynamic>? _messages;
  StreamSubscription<bool>? _youtubeFull;
  String? _error;
  bool _finished = false;
  late bool _broken = widget.video['broken'] == 1;

  /// Vídeo ocupando a tela toda, sem as barras.
  bool _full = false;

  /// A janela já estava em tela cheia (F11) antes do botão?
  bool _wasFullScreen = false;

  /// Contagem na tela. Ela corre enquanto o vídeo carrega por trás.
  int _count = 3;
  Timer? _countdown;
  final _beep = AudioPlayer();
  bool _videoReady = false;
  bool _started = false;

  /// Se o player não avisar que está pronto, começa mesmo assim.
  Timer? _giveUp;

  @override
  void initState() {
    super.initState();
    _countdown = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _count--);
      _play(_count == 0 ? 'bip-final' : 'bip');
      if (_count == 0) {
        timer.cancel();
        _tryStart();
      }
    });
    _play('bip');
    // A música já abre em tela cheia; Esc ou o botão do canto voltam ao normal.
    WidgetsBinding.instance.addPostFrameCallback((_) => _setFull(true));
    _start();
  }

  /// Sem som na máquina, a contagem segue só na tela.
  Future<void> _play(String name) async {
    try {
      await _beep.play(AssetSource('sounds/$name.wav'));
    } catch (_) {}
  }

  Future<void> _start() async {
    try {
      final dir = await _playerFolder();

      await _controller.initialize();
      await _controller.setPopupWindowPolicy(WebviewPopupWindowPolicy.deny);
      await _controller.addVirtualHostNameMapping(
          _host, dir.path, WebviewHostResourceAccessKind.allow);
      _messages = _controller.webMessage.listen(_onMessage);
      // O botão de tela cheia do próprio YouTube só expande dentro do quadro;
      // o app precisa acompanhar.
      _youtubeFull = _controller.containsFullScreenElementChanged.listen(_setFull);
      await _controller.loadUrl('https://$_host/player.html?v=${widget.video['youtube_id']}');
      if (!mounted) return;
      _giveUp = Timer(const Duration(seconds: 10), _onVideoReady);
      setState(() {});
    } catch (e) {
      if (mounted) setState(() => _error = 'Não foi possível abrir o player: $e');
    }
  }

  void _onMessage(dynamic message) {
    if (!mounted || _finished) return;
    if (message == 'ready') {
      _onVideoReady();
    } else if (message == 'ended') {
      _finished = true;
      Navigator.pop(context, SongEnd.finished);
    } else if ('$message'.startsWith('error:')) {
      // Vídeo que o YouTube recusa já fica marcado para correção.
      _markBroken(true);
      if (const ['error:100', 'error:101', 'error:150'].contains(message)) {
        // Sai também da lista do celular. Sem internet ou sem rodada, deixa pra lá.
        final id = widget.video['youtube_id'] as String;
        youtubeWorks().then((works) async {
          if (works) await Online().reject([id]);
        }).catchError((_) {});
      }
      _setFull(false);
      setState(() => _error =
          'O YouTube não deixou tocar este vídeo ($message). Tente outro link da mesma música.');
    }
  }

  void _onVideoReady() {
    _giveUp?.cancel();
    _videoReady = true;
    _tryStart();
  }

  /// Começa quando a contagem terminou e o vídeo está pronto.
  void _tryStart() {
    if (!mounted || _started || _count > 0 || !_videoReady || _error != null) return;
    setState(() => _started = true);
    _controller.executeScript('start()');
  }

  /// Cobre o vídeo parado enquanto o cantor se prepara.
  Widget _getReady() {
    final singer = widget.singer;
    return ColoredBox(
      color: AppColors.stage,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(singer == null ? 'Prepare-se!' : 'Prepare-se, $singer!',
                  style: const TextStyle(
                      fontFamily: displayFont, fontSize: 48, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text('${widget.video['title']} • ${widget.video['artist']}',
                  style: const TextStyle(fontSize: 22, color: AppColors.muted)),
              SizedBox(
                height: 240,
                child: Center(
                  child: _count == 0
                      ? const Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(),
                            SizedBox(height: 16),
                            Text('Carregando a música...', style: TextStyle(fontSize: 22)),
                          ],
                        )
                      : AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          transitionBuilder: (child, animation) => ScaleTransition(
                              scale: animation,
                              child: FadeTransition(opacity: animation, child: child)),
                          child: Text('$_count',
                              key: ValueKey(_count),
                              style: const TextStyle(
                                  fontFamily: displayFont,
                                  fontSize: 200,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.neon)),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _markBroken(bool broken) async {
    setState(() => _broken = broken);
    await Db.instance.setBroken(widget.video['id'] as int, broken);
  }

  void _seek(int seconds) =>
      _controller.executeScript('player.seekTo(player.getCurrentTime() + $seconds, true)');

  void _togglePause() => _controller.executeScript(
      'player.getPlayerState() === 1 ? player.pauseVideo() : player.playVideo()');

  /// Encerra antes do fim. Pergunta antes, para um clique sem querer não custar a nota.
  Future<void> _quit() async {
    if (_finished) return;
    // Pausa: o vídeo não pode acabar com a pergunta aberta.
    await _controller.executeScript('window.wasPlaying = player.getPlayerState() === 1;'
        'player.pauseVideo()');
    if (!mounted) return;
    final quit = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Encerrar a música?'),
        content: const Text('Quem não cantou até o fim leva uma nota baixa.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Continuar cantando')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true), child: const Text('Encerrar')),
        ],
      ),
    );
    if (!mounted || _finished) return;
    if (quit == true) {
      _finished = true;
      Navigator.pop(context, SongEnd.quit);
    } else {
      await _controller.executeScript('if (window.wasPlaying) player.playVideo()');
    }
  }

  Future<void> _setFull(bool full) async {
    if (full == _full || !mounted) return;
    setState(() => _full = full);
    if (full) {
      _wasFullScreen = await windowManager.isFullScreen();
      if (!mounted) return;
    } else if (_controller.value.isInitialized) {
      await _controller.executeScript(
          'if (document.fullscreenElement) document.exitFullscreen()');
    }
    await windowManager.setFullScreen(full || _wasFullScreen);
  }

  Widget _bar() {
    final ready = _controller.value.isInitialized && _error == null && _started;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Row(
        children: [
          // Os botões quebram de linha em telas estreitas.
          Expanded(
            child: Wrap(spacing: 12, runSpacing: 8, children: [
          OutlinedButton.icon(
              onPressed: ready ? () => _seek(-10) : null,
              icon: const Icon(Icons.replay_10),
              label: const Text('Voltar 10s')),
          FilledButton.icon(
              onPressed: ready ? _togglePause : null,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Tocar / pausar')),
          OutlinedButton.icon(
              onPressed: ready ? () => _seek(10) : null,
              icon: const Icon(Icons.forward_10),
              label: const Text('Avançar 10s')),
          OutlinedButton.icon(
              onPressed: ready ? () => _setFull(true) : null,
              icon: const Icon(Icons.fullscreen),
              label: const Text('Tela cheia')),
          OutlinedButton.icon(
              onPressed: () => _markBroken(!_broken),
              icon: Icon(_broken ? Icons.flag : Icons.flag_outlined),
              label: Text(_broken ? 'Marcado com problema' : 'Link com problema')),
          OutlinedButton.icon(
              onPressed: ready ? _quit : null,
              icon: const Icon(Icons.stop),
              label: const Text('Encerrar música')),
            ]),
          ),
          if (widget.upNext != null)
            Text(widget.upNext!, style: const TextStyle(fontSize: 18, color: Color(0xFF00E5FF))),
          if (widget.leader != null) ...[
            const SizedBox(width: 32),
            Text(widget.leader!,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ],
      ),
    );
  }

  @override
  void dispose() {
    // A música acabou ou o cantor voltou: a janela fica como estava antes.
    if (_full && !_wasFullScreen) windowManager.setFullScreen(false);
    _countdown?.cancel();
    _beep.dispose();
    _giveUp?.cancel();
    _messages?.cancel();
    _youtubeFull?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Widget body;
    if (_error != null) {
      body = Center(child: Text(_error!, style: const TextStyle(fontSize: 20)));
    } else if (_controller.value.isInitialized) {
      body = Webview(_controller);
    } else {
      body = const Center(child: CircularProgressIndicator());
    }
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => _setFull(false)},
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: _full ? null : AppBar(title: Text(widget.video['title'] as String)),
          body: Column(
            children: [
              // O Stack fica sempre na árvore para o vídeo não recarregar.
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    body,
                    if (!_started && _error == null) _getReady(),
                    if (_full)
                      Positioned(
                        top: 16,
                        right: 16,
                        child: Row(
                          children: [
                            if (_started && _error == null) ...[
                              IconButton.filledTonal(
                                tooltip: 'Encerrar música',
                                iconSize: 32,
                                onPressed: _quit,
                                icon: const Icon(Icons.stop),
                              ),
                              const SizedBox(width: 12),
                            ],
                            IconButton.filledTonal(
                              tooltip: 'Sair da tela cheia',
                              iconSize: 32,
                              onPressed: () => _setFull(false),
                              icon: const Icon(Icons.fullscreen_exit),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              if (!_full) _bar(),
            ],
          ),
        ),
      ),
    );
  }
}
