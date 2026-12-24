#!/usr/bin/env python3
"""Gera site/canteai/index.html: a lista de músicas para abrir no celular.

Rode de novo sempre que o repertório ou os links com problema mudarem.
"""
import base64
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


broken = set(re.findall(r"'([\w-]{11})'", read('lib/broken_links.dart')))
songs = [r for r in json.loads(read('assets/musicas/repertorio.json')) if r[3] not in broken]
seen = {r[3] for r in songs}
for title, artist, video in re.findall(r"title: '([^']*)', artist: '([^']*)', id: '([^']*)'",
                                       read('lib/seed_songs.dart')):
    if video not in seen and video not in broken:
        songs.append(['Rock Nacional', title, artist, video])
songs.sort(key=lambda r: r[1])


def font(name):
    return base64.b64encode((ROOT / 'assets/fonts' / name).read_bytes()).decode()


data = json.dumps(songs, ensure_ascii=False, separators=(',', ':')).replace('</', '<\\/')
page = (read('tools/site_modelo.html')
        .replace('__BRICOLAGE__', font('BricolageGrotesque_800ExtraBold.ttf'))
        .replace('__FIGTREE__', font('Figtree_400Regular.ttf'))
        .replace('__FIGTREE_BOLD__', font('Figtree_800ExtraBold.ttf'))
        .replace('__ICONE__', 'data:image/png;base64,' + base64.b64encode(
            (ROOT / 'assets/icone/favicon.png').read_bytes()).decode())
        .replace('__MUSICAS__', data))
out = ROOT / 'site/canteai/index.html'
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text(page, encoding='utf-8')
print(f'{len(songs)} músicas em {out.relative_to(ROOT)} ({out.stat().st_size // 1024} KB)')
