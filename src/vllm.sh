IMAGE=vllm/vllm-openai-cpu:v0.35.0
MODEL=Qwen/Qwen2.5-0.5B-Instruct
lab_install_helpers
lab_pull "$IMAGE"
sudo install -d -m 0755 /opt/lab/vllm/hf
sudo docker rm -f vllm >/dev/null 2>&1 || true
# A small model, on CPU: the lab is about the platform around the model, not
# about the model. Served as "qwen", OpenAI-compatible, on 8000.
sudo docker run -d --name vllm --restart unless-stopped --network host --shm-size=2g \
  -e VLLM_CPU_KVCACHE_SPACE=1 -e VLLM_CPU_OMP_THREADS_BIND=auto \
  -v /opt/lab/vllm/hf:/root/.cache/huggingface "$IMAGE" \
  --model "$MODEL" --served-model-name qwen --host 0.0.0.0 --port 8000 \
  --max-model-len 2048 --dtype bfloat16
# The model downloads and loads after the box is up; the box does not wait for
# it, so a slow download is a slow model, not a failed machine.
echo "vLLM is loading $MODEL; it answers on :8000 when 'curl -s localhost:8000/health' does."
