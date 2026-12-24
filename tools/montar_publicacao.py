#!/usr/bin/env python3
"""Gera publicar-vps.sh: server/instalar.sh com o servidor e a página dentro.

Na máquina de quem publica: ssh usuario@vps "bash -s" < publicar-vps.sh
"""
import base64
import gzip
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def pack(path):
    return base64.encodebytes(gzip.compress((ROOT / path).read_bytes(), 9, mtime=0)).decode().strip()


script = ((ROOT / 'server/instalar.sh').read_text(encoding='utf-8')
          .replace('__SERVIDOR__', pack('server/canteai_server.py'))
          .replace('__PAGINA__', pack('site/canteai/index.html')))
(ROOT / 'publicar-vps.sh').write_bytes(script.encode())
