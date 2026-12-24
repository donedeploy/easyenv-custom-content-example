The team's apps call LiteLLM on port 4000 with the model name `chat`. Behind
it, the model server on this machine (port 8001) serves the model `qwen-mini`.

Every call fails: `~/gateway/ask.sh 'Say hi'` shows the error.

Fix LiteLLM so that `chat` answers. Its config is `~/gateway/config.yaml`;
restart it with `sudo docker restart litellm`. Do not change the model server
or the apps: they keep calling `chat`.
