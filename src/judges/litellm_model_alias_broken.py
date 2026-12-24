ASK = ("curl -s -m 30 http://127.0.0.1:4000/v1/chat/completions "
       "-H \"Authorization: Bearer $(cat /opt/lab/litellm/master_key)\" -H 'Content-Type: application/json' "
       "-d '" + json.dumps(dict(model="chat", messages=[dict(role="user", content="judge")])) + "'")
if check('the model "chat" answers through LiteLLM', ASK,
         lambda rc, out: '"choices"' in out, tries=6, delay=10, root=True):
    check("and the answer comes from qwen-mini", ASK,
          lambda rc, out: "hello from qwen-mini" in out, root=True)
finish()
