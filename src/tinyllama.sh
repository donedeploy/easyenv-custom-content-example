IMAGE=ghcr.io/ggml-org/llama.cpp:server-v1.2.0
MODEL_URL=https://huggingface.co/TheBloke/TinyLlama-1.1B-Chat-v1.0-GGUF/resolve/main/tinyllama-1.1b-chat-v1.0.Q4_K_M.gguf
MODEL_SHA256=9fecc3b3cd76bba89d504f29b616eedf7da85b96540e490ca5824d3f7d2776a0
lab_install_helpers
lab_pull "$IMAGE"
sudo install -d -m 0755 /opt/lab/tinyllama
# TinyLlama 1.1B Chat, 4-bit, on llama.cpp's server. It stands in for vLLM in
# the lab: EasyEnv boxes run on a CPU model without AVX2 or AVX512, which the
# vLLM CPU build needs, and llama.cpp picks the CPU code it runs at start-up,
# so it serves on any x86 machine. OpenAI-compatible as "tinyllama" on 8000,
# Prometheus metrics on /metrics.
if ! echo "$MODEL_SHA256  /opt/lab/tinyllama/model.gguf" | sha256sum -c --status 2>/dev/null; then
  sudo curl -fsSL --retry 3 -o /opt/lab/tinyllama/model.gguf.part "$MODEL_URL"
  echo "$MODEL_SHA256  /opt/lab/tinyllama/model.gguf.part" | sha256sum -c --status
  sudo mv /opt/lab/tinyllama/model.gguf.part /opt/lab/tinyllama/model.gguf
fi
sudo docker rm -f tinyllama >/dev/null 2>&1 || true
sudo docker run -d --name tinyllama --restart unless-stopped --network host \
  -v /opt/lab/tinyllama:/models:ro "$IMAGE" \
  -m /models/model.gguf --alias tinyllama --host 0.0.0.0 --port 8000 --metrics \
  -c 2048 -t "$(nproc)" >/dev/null
lab_wait http://127.0.0.1:8000/health 300
echo "TinyLlama: http://$(hostname -I | awk '{print $1}'):8000/v1  model \"tinyllama\""
