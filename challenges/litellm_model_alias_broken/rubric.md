Two faults in `model_list`: `api_base` is `http://127.0.0.1:8001` without `/v1`
(the server answers only under `/v1`, so the call is a 404), and the upstream
model is `hosted_vllm/qwen` while the server serves `qwen-mini`. Both must be
fixed: `model: hosted_vllm/qwen-mini`, `api_base: http://127.0.0.1:8001/v1`.
Renaming the alias, or changing ask.sh, is not a fix.
