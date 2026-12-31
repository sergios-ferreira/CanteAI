#!/usr/bin/env python3
"""Gera publicar-vps.sh (server/instalar.sh com o servidor e a página dentro)
e publicar-vps.bat, o mesmo num arquivo só para rodar no Windows.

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

# Para o Windows: um .bat só, com o script dentro, depois da marca.
bat = (ROOT / 'tools/publicar-vps.bat').read_text(encoding='utf-8')
(ROOT / 'publicar-vps.bat').write_bytes(
    (bat + '#__SCRIPT__\n' + script).replace('\r\n', '\n').replace('\n', '\r\n').encode())
