import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:webview_windows/webview_windows.dart';
import 'package:window_manager/window_manager.dart';

import '../db.dart';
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
          if (wanted) window.player.playVideo();
        },
        onStateChange: (e) => { if (e.data === YT.PlayerState.ENDED) send('ended'); },
        onError: (e) => send('error:' + e.data)
      }
    });
  }
</script>
''';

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

  /// Contagem antes de a música começar; null depois que ela começa.
  int? _count = 3;
  Timer? _countdown;

  /// Se o player não avisar que está pronto, conta mesmo assim.
  Timer? _giveUp;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final dir = Directory(p.join((await getApplicationSupportDirectory()).path, 'player'));
      await dir.create(recursive: true);
      await File(p.join(dir.path, 'player.html')).writeAsString(_page);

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
      _giveUp = Timer(const Duration(seconds: 10), _startCountdown);
      setState(() {});
    } catch (e) {
      if (mounted) setState(() => _error = 'Não foi possível abrir o player: $e');
    }
  }

  void _onMessage(dynamic message) {
    if (!mounted || _finished) return;
    if (message == 'ready') {
      _startCountdown();
    } else if (message == 'ended') {
      _finished = true;
      Navigator.pop(context, true);
    } else if ('$message'.startsWith('error:')) {
      // Vídeo que o YouTube recusa já fica marcado para correção.
      _markBroken(true);
      setState(() => _error =
          'O YouTube não deixou tocar este vídeo ($message). Tente outro link da mesma música.');
    }
  }

  void _startCountdown() {
    if (!mounted || _countdown != null || _error != null) return;
    _giveUp?.cancel();
    setState(() {
      _countdown = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (_error != null) {
          timer.cancel();
        } else if (_count! > 1) {
          setState(() => _count = _count! - 1);
        } else {
          timer.cancel();
          setState(() => _count = null);
          _controller.executeScript('start()');
        }
      });
    });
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
                  child: _countdown == null
                      ? const CircularProgressIndicator()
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

  Future<void> _setFull(bool full) async {
    if (full == _full || !mounted) return;
    setState(() => _full = full);
    if (full) {
      _wasFullScreen = await windowManager.isFullScreen();
    } else {
      await _controller.executeScript(
          'if (document.fullscreenElement) document.exitFullscreen()');
    }
    await windowManager.setFullScreen(full || _wasFullScreen);
  }

  Widget _bar() {
    final ready = _controller.value.isInitialized && _error == null && _count == null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Row(
        children: [
          OutlinedButton.icon(
              onPressed: ready ? () => _seek(-10) : null,
              icon: const Icon(Icons.replay_10),
              label: const Text('Voltar 10s')),
          const SizedBox(width: 12),
          FilledButton.icon(
              onPressed: ready ? _togglePause : null,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Tocar / pausar')),
          const SizedBox(width: 12),
          OutlinedButton.icon(
              onPressed: ready ? () => _seek(10) : null,
              icon: const Icon(Icons.forward_10),
              label: const Text('Avançar 10s')),
          const SizedBox(width: 12),
          OutlinedButton.icon(
              onPressed: ready ? () => _setFull(true) : null,
              icon: const Icon(Icons.fullscreen),
              label: const Text('Tela cheia')),
          const SizedBox(width: 12),
          OutlinedButton.icon(
              onPressed: () => _markBroken(!_broken),
              icon: Icon(_broken ? Icons.flag : Icons.flag_outlined),
              label: Text(_broken ? 'Marcado com problema' : 'Link com problema')),
          const Spacer(),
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
                    if (_count != null && _error == null) _getReady(),
                    if (_full)
                      Positioned(
                        top: 16,
                        right: 16,
                        child: IconButton.filledTonal(
                          tooltip: 'Sair da tela cheia',
                          iconSize: 32,
                          onPressed: () => _setFull(false),
                          icon: const Icon(Icons.fullscreen_exit),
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
