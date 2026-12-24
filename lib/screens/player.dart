import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:webview_windows/webview_windows.dart';

import '../db.dart';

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
  function onYouTubeIframeAPIReady() {
    window.player = new YT.Player('player', {
      videoId: new URLSearchParams(location.search).get('v'),
      playerVars: {autoplay: 1, rel: 0, origin: location.origin},
      events: {
        onStateChange: (e) => { if (e.data === YT.PlayerState.ENDED) send('ended'); },
        onError: (e) => send('error:' + e.data)
      }
    });
  }
</script>
''';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key, required this.video, this.upNext, this.leader});

  final DbRow video;

  /// Textos da barra inferior.
  final String? upNext;
  final String? leader;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  final _controller = WebviewController();
  StreamSubscription<dynamic>? _messages;
  String? _error;
  bool _finished = false;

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
      await _controller.loadUrl('https://$_host/player.html?v=${widget.video['youtube_id']}');
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) setState(() => _error = 'Não foi possível abrir o player: $e');
    }
  }

  void _onMessage(dynamic message) {
    if (!mounted || _finished) return;
    if (message == 'ended') {
      _finished = true;
      Navigator.pop(context, true);
    } else if ('$message'.startsWith('error:')) {
      setState(() => _error =
          'O YouTube não deixou tocar este vídeo ($message). Tente outro link da mesma música.');
    }
  }

  void _seek(int seconds) =>
      _controller.executeScript('player.seekTo(player.getCurrentTime() + $seconds, true)');

  void _togglePause() => _controller.executeScript(
      'player.getPlayerState() === 1 ? player.pauseVideo() : player.playVideo()');

  Widget _bar() {
    final ready = _controller.value.isInitialized && _error == null;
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
    _messages?.cancel();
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
    return Scaffold(
      appBar: AppBar(title: Text(widget.video['title'] as String)),
      body: Column(children: [Expanded(child: body), _bar()]),
    );
  }
}
