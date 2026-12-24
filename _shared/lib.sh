# --- platform-lab shared steps (copied into every spice.sh by build.sh) ------
# What every machine of the lab needs: a way to find its siblings, a way to pull
# images through the EasyEnv mirror, and a timer that keeps its config pointing
# at siblings that come up later than it does.

lab_install_helpers() {
  sudo install -d -m 0755 /opt/lab /opt/lab/bin
  sudo tee /opt/lab/bin/sibling >/dev/null <<'PY'
#!/usr/bin/env python3
"""Print the address of this workspace's box built from recipes/<name>.

Usage: sibling <name>   (exit 1 and print nothing when there is none yet)
The box asks EasyEnv which boxes share its workspace (v1/vm/box), with the
token EasyEnv wrote into /etc/box_configs.json.
"""
import json, os, sys, urllib.request

CACHE = '/opt/lab/siblings.json'
want = '-r-' + sys.argv[1]

def found(siblings):
    for uuid, ip in siblings.items():
        if uuid.endswith(want) and ip:
            print(ip)
            sys.exit(0)

try:
    conf = json.load(open('/etc/box_configs.json'))
    req = urllib.request.Request(
        conf['easyenv_host'].rstrip('/') + '/v1/vm/box',
        headers={
            'Authorization': 'Bearer ' + conf['api_token'],
            'Accept': 'application/json',
            # The edge in front of the API refuses urllib's own agent with a 403
            # (Cloudflare 1010), so without this no box ever found a sibling.
            'User-Agent': 'easyenv-platform-lab/1',
        },
    )
    data = json.load(urllib.request.urlopen(req, timeout=10))
    siblings = {(b.get('recipe') or {}).get('uuid', ''): b.get('box_ip') or ''
                for b in data.get('sibling_boxes') or []}
    tmp = CACHE + '.tmp'
    with open(tmp, 'w') as fh:
        json.dump(siblings, fh)
    os.replace(tmp, CACHE)
except Exception:
    # The box's API token lives an hour, so the API stops answering this box
    # long before the lab is done. The siblings it saw while it could are kept,
    # and their addresses do not change for the life of the workspace.
    try:
        siblings = json.load(open(CACHE))
    except Exception:
        sys.exit(1)
found(siblings)
sys.exit(1)
PY
  sudo chmod 0755 /opt/lab/bin/sibling
}

# lab_image <image>: the image name to pull. Docker Hub goes through the mirror
# on its own (daemon.json); ghcr.io and quay.io do not, so they are asked of the
# mirror group first and of the registry itself when the mirror does not have them.
lab_pull() {
  local image="$1" mirror
  mirror=$(python3 -c "import json;print(json.load(open('/etc/box_configs.json')).get('docker_repository',''))" 2>/dev/null || true)
  case "$image" in
    ghcr.io/*|quay.io/*)
      if [ -n "$mirror" ] && sudo docker pull "$mirror/${image#*/}" >/dev/null 2>&1; then
        sudo docker tag "$mirror/${image#*/}" "$image"
        return 0
      fi
      ;;
  esac
  sudo docker pull "$image" >/dev/null
}

# lab_wire <name>: run /opt/lab/<name>/render now and every 30 seconds after.
# render writes the config from the siblings it can find and restarts the
# service only when the config changed, so a sibling that boots later is
# picked up without anyone touching the box.
lab_wire() {
  local name="$1"
  sudo tee "/etc/systemd/system/lab-$name-wire.service" >/dev/null <<UNIT
[Unit]
Description=Point $name at its siblings
After=docker.service network-online.target
[Service]
Type=oneshot
ExecStart=/opt/lab/$name/render
UNIT
  sudo tee "/etc/systemd/system/lab-$name-wire.timer" >/dev/null <<UNIT
[Unit]
Description=Keep $name pointed at its siblings
[Timer]
OnBootSec=20s
OnUnitActiveSec=30s
[Install]
WantedBy=timers.target
UNIT
  sudo systemctl daemon-reload
  sudo /opt/lab/"$name"/render
  sudo systemctl enable --now "lab-$name-wire.timer" >/dev/null
}

# lab_wait <url> <seconds>: wait for an HTTP answer below 500.
lab_wait() {
  local url="$1" left="${2:-300}" code
  while [ "$left" -gt 0 ]; do
    code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 "$url" || true)
    if [ -n "$code" ] && [ "$code" != "000" ] && [ "$code" -lt 500 ]; then return 0; fi
    sleep 5; left=$((left - 5))
  done
  echo "No answer from $url" >&2
  return 1
}
# --- end of shared steps -----------------------------------------------------
