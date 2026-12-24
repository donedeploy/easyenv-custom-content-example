IMAGE=ghcr.io/berriai/litellm:v1.115.0
lab_install_helpers
lab_pull "$IMAGE"
sudo install -d -m 0755 /opt/lab/litellm
if [ ! -s /opt/lab/litellm/master_key ]; then
  echo "sk-lab-$(openssl rand -hex 12)" | sudo tee /opt/lab/litellm/master_key >/dev/null
fi
sudo cp /opt/lab/litellm/master_key /home/easyenv/LITELLM_MASTER_KEY
sudo chown easyenv: /home/easyenv/LITELLM_MASTER_KEY
sudo tee /opt/lab/litellm/render >/dev/null <<'RENDER'
#!/bin/bash
# The gateway in front of the models: "tinyllama" goes to the TinyLlama sibling,
# "qwen" to a vLLM sibling when the workspace has one, traces go to the
# collector. Before TinyLlama is up its model is pointed nowhere, and calls
# fail with a connection error rather than going somewhere else.
set -u
IMAGE=ghcr.io/berriai/litellm:v1.115.0
TINY=$(/opt/lab/bin/sibling tinyllama || true)
VLLM=$(/opt/lab/bin/sibling vllm || true)
OTEL=$(/opt/lab/bin/sibling otel || true)
if [ -n "$TINY" ]; then TINY_BASE="http://$TINY:8000/v1"; else TINY_BASE="http://127.0.0.1:9/v1"; fi
CALLBACKS="[]"
[ -n "$OTEL" ] && CALLBACKS='["otel"]'
QWEN=""
[ -n "$VLLM" ] && QWEN="
  - model_name: qwen
    litellm_params:
      model: hosted_vllm/qwen
      api_base: http://$VLLM:8000/v1"
cat > /opt/lab/litellm/config.new <<YAML
model_list:
  - model_name: tinyllama
    litellm_params:
      model: openai/tinyllama
      api_base: $TINY_BASE
      api_key: none$QWEN
litellm_settings:
  callbacks: $CALLBACKS
  request_timeout: 120
general_settings:
  master_key: os.environ/LITELLM_MASTER_KEY
YAML
echo "OTEL=$OTEL" >> /opt/lab/litellm/config.new
if ! cmp -s /opt/lab/litellm/config.new /opt/lab/litellm/state || ! docker inspect litellm >/dev/null 2>&1; then
  cp /opt/lab/litellm/config.new /opt/lab/litellm/state
  sed '/^OTEL=/d' /opt/lab/litellm/config.new > /opt/lab/litellm/config.yaml
  docker rm -f litellm >/dev/null 2>&1 || true
  docker run -d --name litellm --restart unless-stopped --network host \
    -e LITELLM_MASTER_KEY="$(cat /opt/lab/litellm/master_key)" \
    -e OTEL_EXPORTER=otlp_http -e OTEL_ENDPOINT="http://${OTEL:-127.0.0.1}:4318/v1/traces" \
    -e OTEL_SERVICE_NAME=litellm \
    -v /opt/lab/litellm/config.yaml:/app/config.yaml:ro "$IMAGE" \
    --config /app/config.yaml --port 4000 >/dev/null
  echo "litellm: config written (tinyllama=${TINY:-none}, vllm=${VLLM:-none}, otel=${OTEL:-none})"
fi
rm -f /opt/lab/litellm/config.new
RENDER
sudo chmod 0755 /opt/lab/litellm/render
lab_wire litellm
lab_wait http://127.0.0.1:4000/health/liveliness 300
echo "LiteLLM: http://$(hostname -I | awk '{print $1}'):4000  key in ~/LITELLM_MASTER_KEY"
