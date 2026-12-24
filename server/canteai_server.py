#!/usr/bin/env python3
"""Servidor do CanteAí na VPS: entrega a página e guarda as escolhas da noite.

Só usa a biblioteca padrão do Python. Sem banco de dados: um arquivo por dia,
dados/AAAA-MM-DD.json.

    python3 canteai_server.py --porta 8095
"""
import argparse
import datetime
import hmac
import json
import os
import secrets
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

HERE = Path(__file__).resolve().parent
MAX_PEOPLE = 60
MAX_BODY = 4096
lock = threading.Lock()


class Refused(Exception):
    def __init__(self, status, message):
        self.status, self.message = status, message


def page():
    for path in (HERE / 'index.html', HERE.parent / 'site/canteai/index.html'):
        if path.is_file():
            return path.read_bytes()
    raise Refused(404, 'Página não encontrada.')


def read(path):
    return json.loads(path.read_text(encoding='utf-8'))


def write(path, content):
    temp = path.with_suffix('.tmp')
    temp.write_text(json.dumps(content, ensure_ascii=False, indent=1), encoding='utf-8')
    os.replace(temp, path)


def latest(data):
    """O arquivo mais novo e o que há nele. A noite atual é a última da lista."""
    files = sorted(data.glob('????-??-??.json'))
    if not files:
        return None, {'noites': []}
    return files[-1], read(files[-1])


def public(night):
    """O que qualquer um pode ver: sem as senhas de edição de cada pessoa."""
    if not night or not night['aberta']:
        return {'aberta': False}
    return {
        'aberta': True,
        'noite': night['id'],
        'rodadas': night['rodadas'],
        'pessoas': [{'id': p['id'], 'nome': p['nome'], 'pronto': p['pronto'],
                     'musicas': p['musicas']} for p in night['pessoas']],
    }


def check_owner(data, key):
    """A primeira chave que abrir uma rodada passa a ser a dona.

    Para trocar de computador, apague dados/chave.txt.
    """
    if not 16 <= len(key) <= 100:
        raise Refused(403, 'Chave inválida.')
    file = data / 'chave.txt'
    if not file.exists():
        file.write_text(key, encoding='utf-8')
    if not hmac.compare_digest(file.read_text(encoding='utf-8').encode(), key.encode()):
        raise Refused(403, 'Só o computador do karaokê pode fazer isso.')


def handle(data, action, body, key):
    file, content = latest(data)
    night = content['noites'][-1] if content['noites'] else None

    if action in ('abrir', 'fechar'):
        check_owner(data, key)
        if night:
            night['aberta'] = False
            write(file, content)
        if action == 'fechar':
            return public(night)
        rounds = body.get('rodadas')
        if type(rounds) is not int or not 1 <= rounds <= 10:
            raise Refused(400, 'Rodadas: de 1 a 10.')
        today = data / f'{datetime.date.today().isoformat()}.json'
        content = read(today) if today.exists() else {'noites': []}
        night = {'id': secrets.token_hex(4), 'aberta': True, 'rodadas': rounds, 'pessoas': []}
        content['noites'].append(night)
        write(today, content)
        return public(night)

    if not night or not night['aberta'] or body.get('noite') != night['id']:
        raise Refused(409, 'Essa rodada já foi encerrada.')

    if action == 'entrar':
        name = ' '.join(str(body.get('nome', '')).split())[:24]
        if not name:
            raise Refused(400, 'Escreva o seu nome.')
        if any(p['nome'].lower() == name.lower() for p in night['pessoas']):
            raise Refused(409, 'Já tem alguém com esse nome. Use outro.')
        if len(night['pessoas']) >= MAX_PEOPLE:
            raise Refused(409, 'A rodada está cheia.')
        person = {'id': secrets.token_hex(4), 'senha': secrets.token_hex(8),
                  'nome': name, 'pronto': False, 'musicas': {}}
        night['pessoas'].append(person)
        write(file, content)
        return {'pessoa': person['id'], 'senha': person['senha'], 'nome': name}

    if action == 'salvar':
        person = next((p for p in night['pessoas'] if p['id'] == body.get('pessoa')), None)
        if not person or person['senha'] != body.get('senha'):
            raise Refused(403, 'Entre de novo com o seu nome.')
        songs = body.get('musicas')
        rounds = {str(r) for r in range(1, night['rodadas'] + 1)}
        if (not isinstance(songs, dict) or set(songs) != rounds
                or not all(isinstance(v, str) and len(v) == 11 for v in songs.values())):
            raise Refused(400, f'Escolha as {night["rodadas"]} músicas antes de salvar.')
        person['musicas'], person['pronto'] = songs, True
        write(file, content)
        return {'ok': True}

    raise Refused(404, 'Não existe.')


def make_handler(data):
    class Handler(BaseHTTPRequestHandler):
        timeout = 20

        def reply(self, status, body, kind='application/json; charset=utf-8'):
            if not isinstance(body, bytes):
                body = json.dumps(body, ensure_ascii=False).encode()
            self.send_response(status)
            self.send_header('Content-Type', kind)
            self.send_header('Content-Length', str(len(body)))
            self.send_header('Cache-Control', 'no-store')
            self.send_header('X-Content-Type-Options', 'nosniff')
            self.end_headers()
            self.wfile.write(body)

        def do_GET(self):
            path = self.path.split('?')[0]
            try:
                if path in ('/canteai', '/canteai/'):
                    self.reply(200, page(), 'text/html; charset=utf-8')
                elif path == '/canteai/api/noite':
                    with lock:
                        _, content = latest(data)
                    self.reply(200, public(content['noites'][-1] if content['noites'] else None))
                else:
                    raise Refused(404, 'Não existe.')
            except Refused as e:
                self.reply(e.status, {'erro': e.message})

        def do_POST(self):
            try:
                if not self.path.startswith('/canteai/api/'):
                    raise Refused(404, 'Não existe.')
                size = int(self.headers.get('Content-Length') or 0)
                if not 0 <= size <= MAX_BODY:
                    raise Refused(413, 'Pedido grande demais.')
                body = json.loads(self.rfile.read(size) or b'{}')
                if not isinstance(body, dict):
                    raise ValueError
                with lock:
                    result = handle(data, self.path.rsplit('/', 1)[-1], body,
                                    self.headers.get('X-Chave', ''))
                self.reply(200, result)
            except Refused as e:
                self.reply(e.status, {'erro': e.message})
            except ValueError:
                self.reply(400, {'erro': 'Pedido inválido.'})

        def log_message(self, *args):
            pass

    return Handler


if __name__ == '__main__':
    args = argparse.ArgumentParser()
    args.add_argument('--porta', type=int, default=8095)
    args.add_argument('--host', default='0.0.0.0')
    args.add_argument('--dados', default=str(HERE / 'dados'))
    options = args.parse_args()
    folder = Path(options.dados)
    folder.mkdir(parents=True, exist_ok=True)
    server = ThreadingHTTPServer((options.host, options.porta), make_handler(folder))
    # Quem abre com porta 0 (os testes) descobre aqui qual foi usada.
    print(server.server_address[1], flush=True)
    server.serve_forever()
