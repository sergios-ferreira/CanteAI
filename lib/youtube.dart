import 'dart:convert';

import 'package:http/http.dart' as http;

final _idPattern = RegExp(r'^[A-Za-z0-9_-]{11}$');

/// Extrai o ID do vídeo de um link do YouTube. Retorna null se não for válido.
String? youtubeId(String link) {
  final uri = Uri.tryParse(link.trim());
  if (uri == null) return null;
  final host = uri.host.replaceFirst(RegExp(r'^(www|m|music)\.'), '');
  String? id;
  if (host == 'youtu.be') {
    id = uri.pathSegments.firstOrNull;
  } else if (host == 'youtube.com') {
    id = uri.queryParameters['v'];
    final parts = uri.pathSegments;
    if (id == null && parts.length > 1 && ['embed', 'shorts', 'live'].contains(parts[0])) {
      id = parts[1];
    }
  }
  return id != null && _idPattern.hasMatch(id) ? id : null;
}

String thumbnailUrl(String videoId) => 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';

/// Título e canal via oEmbed (não precisa de chave de API).
Future<({String title, String artist})?> fetchVideoInfo(String videoId) async {
  final uri = Uri.https('www.youtube.com', '/oembed', {
    'url': 'https://www.youtube.com/watch?v=$videoId',
    'format': 'json',
  });
  try {
    final res = await http.get(uri).timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) return null;
    final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    return (title: data['title'] as String? ?? '', artist: data['author_name'] as String? ?? '');
  } catch (_) {
    return null;
  }
}
