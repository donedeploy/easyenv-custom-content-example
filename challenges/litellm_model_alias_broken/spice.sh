#!/bin/bash
set -euo pipefail
# This box stands alone: the recipe's wiring would point LiteLLM at a vLLM
# sibling that a challenge does not have, and would undo the candidate's fix.
sudo systemctl disable --now lab-litellm-wire.timer >/dev/null 2>&1 || true
mkdir -p /home/easyenv/gateway
cat > /home/easyenv/gateway/model_server.py <<'PY'
"""A small OpenAI-compatible server standing in for vLLM: model qwen-mini, under /v1."""
import json, time
from http.server import BaseHTTPRequestHandler, HTTPServer

class H(BaseHTTPRequestHandler):
    def _send(self, code, body):
        data = json.dumps(body).encode()
        self.send_response(code)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if self.path == '/v1/models':
            return self._send(200, {'object': 'list', 'data': [{'id': 'qwen-mini', 'object': 'model'}]})
        self._send(404, {'error': {'message': 'not found: ' + self.path}})

    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers.get('Content-Length') or 0)) or b'{}')
        if self.path != '/v1/chat/completions':
            return self._send(404, {'error': {'message': 'not found: ' + self.path}})
        if body.get('model') != 'qwen-mini':
            return self._send(404, {'error': {'message': 'model not found: %s' % body.get('model')}})
        self._send(200, {
            'id': 'cmpl-lab', 'object': 'chat.completion', 'created': int(time.time()), 'model': 'qwen-mini',
            'choices': [{'index': 0, 'finish_reason': 'stop', 'message': {'role': 'assistant', 'content': 'hello from qwen-mini'}}],
            'usage': {'prompt_tokens': 3, 'completion_tokens': 4, 'total_tokens': 7},
        })

    def log_message(self, *args):
        pass

HTTPServer(('0.0.0.0', 8001), H).serve_forever()
PY
sudo tee /etc/systemd/system/model-server.service >/dev/null <<'UNIT'
[Unit]
Description=The model server LiteLLM sends "chat" to
[Service]
ExecStart=/usr/bin/python3 /home/easyenv/gateway/model_server.py
Restart=always
[Install]
WantedBy=multi-user.target
UNIT
sudo systemctl daemon-reload
sudo systemctl enable --now model-server >/dev/null
cat > /home/easyenv/gateway/config.yaml <<'YAML'
model_list:
  - model_name: chat
    litellm_params:
      model: hosted_vllm/qwen
      api_base: http://127.0.0.1:8001
general_settings:
  master_key: os.environ/LITELLM_MASTER_KEY
YAML
cat > /home/easyenv/gateway/ask.sh <<'SH'
#!/bin/bash
# What the apps do: ask the model "chat" through LiteLLM.
curl -s localhost:4000/v1/chat/completions \
  -H "Authorization: Bearer $(cat ~/LITELLM_MASTER_KEY)" -H 'Content-Type: application/json' \
  -d "{\"model\":\"chat\",\"messages\":[{\"role\":\"user\",\"content\":\"${1:-hi}\"}]}"
echo
SH
chmod +x /home/easyenv/gateway/ask.sh
IMAGE=ghcr.io/berriai/litellm:v1.115.0
sudo docker rm -f litellm >/dev/null 2>&1 || true
sudo docker run -d --name litellm --restart unless-stopped --network host \
  -e LITELLM_MASTER_KEY="$(cat /opt/lab/litellm/master_key)" \
  -v /home/easyenv/gateway/config.yaml:/app/config.yaml:ro "$IMAGE" \
  --config /app/config.yaml --port 4000 >/dev/null
for _ in $(seq 1 60); do curl -sf localhost:4000/health/liveliness >/dev/null && break; sleep 5; done
