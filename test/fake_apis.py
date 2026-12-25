"""YouTube e NVIDIA de mentira, para testar o servidor sem chave nem internet."""
import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

VIDEOS = [('novaMusica1', 'Canção Nova - Fulano - Karaokê', 'PT3M20S', True),
          ('comVozGuia1', 'Canção Nova karaokê com voz', 'PT3M', True),
          ('naoEmbute01', 'Canção Nova Karaokê', 'PT3M', False),
          ('clipeSemKar', 'Canção Nova (clipe oficial)', 'PT3M', True),
          ('ruimDeTocar', 'Outra Canção &amp; Cia - Beltrano (Playback)', 'PT4M', True)]


class Handler(BaseHTTPRequestHandler):
    def reply(self, content):
        body = json.dumps(content).encode()
        self.send_response(200)
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.path.startswith('/search'):
            self.reply({'items': [{'id': {'videoId': v}, 'snippet': {'title': t, 'channelTitle': 'Canal K'}}
                                  for v, t, _, _ in VIDEOS]})
        else:
            self.reply({'items': [{'id': v, 'status': {'embeddable': e}, 'contentDetails': {'duration': d}}
                                  for v, _, d, e in VIDEOS]})

    def do_POST(self):
        self.rfile.read(int(self.headers['Content-Length']))
        answer = '<think>...</think> {"musica": "Canção Nova", "artista": "Fulano", "categoria": "Forró"}'
        self.reply({'choices': [{'message': {'content': answer}}]})

    def log_message(self, *args):
        pass


server = ThreadingHTTPServer(('127.0.0.1', 0), Handler)
print(server.server_address[1], flush=True)
server.serve_forever()
