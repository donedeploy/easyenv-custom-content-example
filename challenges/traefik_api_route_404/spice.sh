#!/bin/bash
set -euo pipefail
sudo systemctl disable --now lab-traefik-wire.timer >/dev/null 2>&1 || true
mkdir -p /home/easyenv/proxy
cat > /home/easyenv/proxy/orders_api.py <<'PY'
"""The orders API: GET /orders on port 9100."""
import json
from http.server import BaseHTTPRequestHandler, HTTPServer

class H(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path.rstrip('/') == '/orders':
            body, code = json.dumps({'orders': [{'id': 1, 'total': 42}], 'served_by': 'orders-api'}).encode(), 200
        else:
            body, code = json.dumps({'error': 'no such path ' + self.path}).encode(), 404
        self.send_response(code)
        self.send_header('Content-Type', 'application/json')
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass

HTTPServer(('127.0.0.1', 9100), H).serve_forever()
PY
sudo tee /etc/systemd/system/orders-api.service >/dev/null <<'UNIT'
[Unit]
Description=The orders API
[Service]
ExecStart=/usr/bin/python3 /home/easyenv/proxy/orders_api.py
Restart=always
[Install]
WantedBy=multi-user.target
UNIT
sudo systemctl daemon-reload
sudo systemctl enable --now orders-api >/dev/null
cat > /home/easyenv/proxy/api.yaml <<'YAML'
http:
  routers:
    orders-api:
      rule: PathPrefix(`/apis`)
      service: orders-api
  middlewares:
    strip-api:
      stripPrefix:
        prefixes: [/api]
  services:
    orders-api:
      loadBalancer:
        servers:
          - url: http://127.0.0.1:9010
YAML
# This Traefik reads only the candidate's folder, live.
sudo docker rm -f traefik >/dev/null 2>&1 || true
sudo docker run -d --name traefik --restart unless-stopped --network host \
  -v /home/easyenv/proxy:/etc/traefik/dynamic:ro traefik:v3.8.3 \
  --entrypoints.web.address=:80 --providers.file.directory=/etc/traefik/dynamic --providers.file.watch=true \
  --api.dashboard=true --api.insecure=true --entrypoints.traefik.address=:8080 --accesslog=true >/dev/null
