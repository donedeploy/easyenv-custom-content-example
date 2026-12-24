IMAGE=traefik:v3.8.3
lab_install_helpers
lab_pull "$IMAGE"
sudo install -d -m 0755 /opt/lab/traefik/dynamic
sudo tee /opt/lab/traefik/render >/dev/null <<'RENDER'
#!/bin/bash
# The lab's one front door on port 80:
#   /llm   -> LiteLLM     /auth -> Keycloak     /metrics -> VictoriaMetrics
# A sibling that is not up yet is routed nowhere (502), not somewhere else.
set -u
IMAGE=traefik:v3.8.3
url() {
  local ip
  ip=$(/opt/lab/bin/sibling "$1" || true)
  if [ -n "$ip" ]; then echo "http://$ip:$2"; else echo "http://127.0.0.1:9"; fi
}
LITELLM=$(url litellm 4000); KEYCLOAK=$(url keycloak 8080); VM=$(url victoriametrics 8428)
OTEL=$(/opt/lab/bin/sibling otel || true)
cat > /opt/lab/traefik/dynamic/routes.new <<YAML
http:
  routers:
    llm:
      rule: PathPrefix(\`/llm\`)
      middlewares: [strip-llm]
      service: litellm
    auth:
      rule: PathPrefix(\`/auth\`)
      service: keycloak
    metrics:
      rule: PathPrefix(\`/metrics\`)
      middlewares: [strip-metrics]
      service: victoriametrics
  middlewares:
    strip-llm: {stripPrefix: {prefixes: [/llm]}}
    strip-metrics: {stripPrefix: {prefixes: [/metrics]}}
  services:
    litellm: {loadBalancer: {servers: [{url: "$LITELLM"}]}}
    keycloak: {loadBalancer: {servers: [{url: "$KEYCLOAK"}]}}
    victoriametrics: {loadBalancer: {servers: [{url: "$VM"}]}}
YAML
# Routes are read live by the file provider; tracing is static config, so a new
# collector restarts Traefik.
mv /opt/lab/traefik/dynamic/routes.new /opt/lab/traefik/dynamic/routes.yaml
STATE="otel=${OTEL:-none}"
if [ "$STATE" != "$(cat /opt/lab/traefik/state 2>/dev/null)" ] || ! docker inspect traefik >/dev/null 2>&1; then
  echo "$STATE" > /opt/lab/traefik/state
  TRACING=""
  [ -n "$OTEL" ] && TRACING="--tracing.otlp.grpc.endpoint=$OTEL:4317 --tracing.otlp.grpc.insecure=true --tracing.serviceName=traefik"
  docker rm -f traefik >/dev/null 2>&1 || true
  # shellcheck disable=SC2086
  docker run -d --name traefik --restart unless-stopped --network host \
    -v /opt/lab/traefik/dynamic:/etc/traefik/dynamic:ro "$IMAGE" \
    --entrypoints.web.address=:80 --entrypoints.prom.address=:8082 \
    --providers.file.directory=/etc/traefik/dynamic --providers.file.watch=true \
    --api.dashboard=true --api.insecure=true --entrypoints.traefik.address=:8080 \
    --metrics.prometheus.entryPoint=prom --accesslog=true $TRACING >/dev/null
  echo "traefik: started ($STATE)"
fi
RENDER
sudo chmod 0755 /opt/lab/traefik/render
lab_wire traefik
lab_wait http://127.0.0.1:8080/api/overview 120
echo "Traefik: http://$(hostname -I | awk '{print $1}')/  dashboard :8080"
