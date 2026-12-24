#!/bin/bash
# Publica o CanteAi em /canteai. Pode rodar de novo para atualizar.
set -eu
DOMINIO=api.riodotempo.com.br
PORTA=8095
APP=/opt/canteai
[ "$(id -u)" = 0 ] || { echo "ERRO: entre na VPS como root."; exit 1; }

# 1. O site do dominio no nginx (antes de mudar qualquer coisa).
SITE=""
for f in /etc/nginx/sites-enabled/* /etc/nginx/conf.d/*.conf; do
  [ -f "$f" ] && grep -Eq "^[[:space:]]*server_name[^#;]*[[:space:]]$DOMINIO([[:space:]]|;)" "$f" && SITE="$(readlink -f "$f")" && break
done
[ -n "$SITE" ] || { echo "ERRO: nao achei o site $DOMINIO no nginx. Nada foi mudado."; exit 1; }
if ss -ltnp | grep -E ":$PORTA\b" | grep -qv python; then
  echo "ERRO: a porta $PORTA ja esta em uso. Nada foi mudado."; exit 1
fi
status() { curl -s -o /dev/null -w '%{http_code}' -H "Host: $DOMINIO" "http://127.0.0.1$1" || true; }
FEA_ANTES="$(status /fea/)"

# 2. Arquivos.
id canteai >/dev/null 2>&1 || useradd --system --no-create-home --shell /usr/sbin/nologin canteai
mkdir -p "$APP/dados"
base64 -d <<'ARQUIVO' | gunzip > "$APP/canteai_server.py"
__SERVIDOR__
ARQUIVO
base64 -d <<'ARQUIVO' | gunzip > "$APP/index.html"
__PAGINA__
ARQUIVO
chmod 755 "$APP"
chmod 644 "$APP/canteai_server.py" "$APP/index.html"
chown -R canteai: "$APP/dados"
chmod 750 "$APP/dados"

# 3. Servico que liga sozinho.
cat > /etc/systemd/system/canteai.service <<UNIT
[Unit]
Description=CanteAi (lista de musicas)
After=network.target

[Service]
User=canteai
ExecStart=/usr/bin/python3 $APP/canteai_server.py --host 127.0.0.1 --porta $PORTA --dados $APP/dados
Restart=always
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=true
ReadWritePaths=$APP/dados

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable canteai >/dev/null 2>&1
systemctl restart canteai

# 4. Caminho /canteai no nginx, com copia de seguranca fora da pasta de sites.
if ! grep -q "location = /canteai" "$SITE"; then
  COPIA="/root/nginx-antes-do-canteai-$(date +%Y%m%d-%H%M%S).conf"
  cp -p "$SITE" "$COPIA"
  cat > /etc/nginx/canteai.inc <<INC
location = /canteai { proxy_pass http://127.0.0.1:$PORTA; proxy_set_header Host \$host; }
location ^~ /canteai/ { proxy_pass http://127.0.0.1:$PORTA; proxy_set_header Host \$host; client_max_body_size 8k; }
INC
  sed -i -E "/^[[:space:]]*server_name[^#;]*[[:space:]]$DOMINIO([[:space:]]|;)/a\\    include /etc/nginx/canteai.inc; # location = /canteai" "$SITE"
  if ! nginx -t 2>/tmp/canteai-nginx.txt; then
    cp -p "$COPIA" "$SITE"
    cat /tmp/canteai-nginx.txt
    echo "ERRO: o nginx recusou. Voltei a configuracao anterior."; exit 1
  fi
  systemctl reload nginx
  echo "Copia da configuracao anterior: $COPIA"
fi

# 5. Conferencia.
sleep 2
echo "Pagina: $(status /canteai)"
echo "Rodada: $(status /canteai/api/noite)"
echo "Fea antes: $FEA_ANTES  depois: $(status /fea/)"
[ "$(status /canteai/api/noite)" = 200 ] || { journalctl -u canteai -n 15 --no-pager; echo "ERRO: o servico nao respondeu."; exit 1; }
echo "---PUBLICADO---"
