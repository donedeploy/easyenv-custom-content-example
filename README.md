# EasyEnv sample: custom recipes, a template and challenges

A working example of what an EasyEnv Organization or Enterprise account can keep
in a repository of its own: **recipes** (machines), a **template** (several
machines brought up together in one lab) and **challenges** (a machine with a
problem planted in it, and a judge that checks the fix).

Everything here was built and tested on EasyEnv: the template brings up seven
machines that find each other and work as one platform, and every challenge's
judge fails until the problem is fixed.

## Use it

1. Copy this repository into a **private** repository of your own (or download
   it as a `.zip`).
2. In EasyEnv, open **Account > Files > Custom Recipes** and, under **Sources**,
   choose **Add source**:
   - **A GitHub repository**: pick your copy and a branch. The repository is
     read through your account's GitHub connection.
   - **An archive in Custom recipes**: upload the `.zip` or `.tar.gz` to Custom
     recipes first, then pick it.
3. EasyEnv syncs the source and shows every folder as **Synced** or **Refused**,
   with the reason. The recipes and the template appear when you create a lab,
   and the challenges in your question library. Only your account sees them.

More in the docs: https://easyenv.io/docs/account/files#custom-recipes

Push a change and sync again to update. Remove the source and its recipes,
template and challenges go with it.

## Layout

```
recipes/<name>/      config.json, spice.sh            a machine
challenges/<name>/   config.json, brief.md, description.md, rubric.md,
                     spice.sh, judge.yaml             a machine with a problem in it
templates/<name>/    config.json                      machines that come up together
```

Names are lowercase letters, digits, `-` and `_`, up to 39 characters.
Anything else in the repository (`src/`, `_shared/`, `build.sh`, this README)
is ignored by EasyEnv.

### A recipe

`config.json`:

```json
{
  "title": "TinyLlama",
  "description": "TinyLlama 1.1B Chat on llama.cpp, OpenAI-compatible on port 8000.",
  "base": "generic/docker",
  "tags": ["ai", "llm"],
  "resources": {"ram": 4096, "cpu": 4, "storage": 15},
  "ports": [{"name": "openai", "port": 8000, "title": "OpenAI API", "type": "service", "default": true}],
  "common_commands": [{"title": "Models", "command": "curl -s localhost:8000/v1/models"}]
}
```

- `base` is an EasyEnv recipe to build on (`generic/docker`, `generic/k3s`,
  ...). Your `spice.sh` runs on top of it.
- `spice.sh` runs once on the machine after it boots, as the machine's user,
  with passwordless `sudo`. Put everything that makes your machine yours there.
- `resources` is held to what your plan allows.
- Keys EasyEnv sets itself (which accounts see a recipe, plans, where it runs)
  are ignored, with a warning in the sync report.

### A challenge

A challenge is a machine with something broken, a brief for the candidate, and
a judge.

- `config.json`: `title`, `base`, `difficulty`, `suggested_time`, and editor
  hints such as `archive_path` and `editor_default_file`. `"base":
  "recipes/traefik"` builds the challenge on one of this repository's own
  recipes. That recipe's `spice.sh` runs first, then the challenge's.
- `spice.sh` plants the problem.
- `brief.md` is what the candidate reads. `description.md` and `rubric.md` are
  for whoever runs the interview.
- `judge.yaml` is an Ansible playbook that runs on the machine and writes its
  result as JSON to `{{ easyenv_judge_results_path }}`:

  ```json
  {"tests": [{"name": "/api/orders reaches the API through Traefik", "passed": false, "message": "404"}]}
  ```

  One row per check. Write the file even when a check fails: a judge that dies
  before writing it reads as "could not grade", not as a failed attempt. The
  judges here are a small Python program inside the playbook
  (`_shared/judge_prelude.py` plus `src/judges/<name>.py`) that turns every
  check into a row.

### A template

```json
{
  "title": "Platform lab",
  "recipes": ["recipes/traefik", "recipes/litellm", "recipes/tinyllama", "recipes/keycloak",
              "recipes/otel", "recipes/victoriametrics", "recipes/kgateway"],
  "primary_recipe": "recipes/traefik"
}
```

`recipes` names this repository's recipes (`recipes/<name>`) or EasyEnv's own
by their id (for example `redis`).

### Machines that find each other

The machines of a lab ask EasyEnv for their siblings: `/etc/box_configs.json`
on each machine holds the API address and a token, and
`GET <easyenv_host>/v1/vm/box` returns the lab's other machines with their
addresses. `_shared/lib.sh` wraps that as `/opt/lab/bin/sibling <name>`, and a
systemd timer rewrites each service's config as siblings come up, so the
machines can start in any order. Two things learned the hard way:

- send a `User-Agent` of your own: the API's edge refuses the default one of
  some HTTP libraries;
- the token is short-lived, so keep the last answer: addresses do not change for
  the life of a lab.

## What is in this sample

| Recipe | What | Port |
|---|---|---|
| `recipes/traefik` | front door: `/llm` LiteLLM, `/auth` Keycloak, `/metrics` VictoriaMetrics | 80, dashboard 8080 |
| `recipes/litellm` | OpenAI-compatible gateway: `tinyllama` to TinyLlama, `qwen` to vLLM when the lab has one | 4000 |
| `recipes/tinyllama` | TinyLlama 1.1B Chat (Q4_K_M) on llama.cpp server, any x86 CPU | 8000 |
| `recipes/vllm` | vLLM on CPU, Qwen2.5 0.5B Instruct as `qwen`. Its CPU build needs AVX2/AVX512, so it is not in the template | 8000 |
| `recipes/keycloak` | realm `platform`, client `lab-service`, user `dev`/`dev` | 8080 `/auth` |
| `recipes/otel` | OpenTelemetry Collector: OTLP in, metrics and span metrics to VictoriaMetrics | 4317, 4318 |
| `recipes/victoriametrics` | metrics store, OTLP and PromQL | 8428 |
| `recipes/kgateway` | k3s with kgateway (Gateway API): `/whoami` in the cluster, `/v1` to LiteLLM | 8080 |

`templates/platform-lab` brings seven of them up together (all but vLLM).

| Challenge | The problem |
|---|---|
| `traefik_api_route_404` | `/api` answers 404 though the API is up |
| `litellm_model_alias_broken` | every call to the `chat` model fails |
| `keycloak_service_token_refused` | the orders service cannot get a token |
| `otel_metrics_miss_victoriametrics` | the collector runs, but no metrics reach VictoriaMetrics |
| `kgateway_route_not_attached` | the shop route never reaches the shop |

The passwords in these recipes (`admin`/`admin`, `dev`/`dev`, the client
secret) are lab defaults for a throwaway machine. Change them in your copy if
your labs need anything else.

## Editing

`recipes/*/spice.sh` and `challenges/*/judge.yaml` are generated, so the shared
steps are written once: edit `_shared/` or `src/`, run `./build.sh`, and commit
both. A hand-written repository needs none of this: one folder with a
`config.json` and a `spice.sh` is a recipe.
