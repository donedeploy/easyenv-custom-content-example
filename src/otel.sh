IMAGE=otel/opentelemetry-collector-contrib:0.167.0
lab_install_helpers
lab_pull "$IMAGE"
sudo install -d -m 0755 /opt/lab/otel
sudo tee /opt/lab/otel/render >/dev/null <<'RENDER'
#!/bin/bash
# Writes the collector's config from the siblings that are up, and restarts it
# when that changed. Metrics go to VictoriaMetrics once there is one; traces
# become metrics (spanmetrics) on the way.
set -u
IMAGE=otel/opentelemetry-collector-contrib:0.167.0
VM=$(/opt/lab/bin/sibling victoriametrics || true)
SCRAPE=""
for pair in tinyllama:8000:/metrics vllm:8000:/metrics keycloak:9000:/auth/metrics traefik:8082:/metrics; do
  name=${pair%%:*}; rest=${pair#*:}; port=${rest%%:*}; path=${rest#*:}
  ip=$(/opt/lab/bin/sibling "$name" || true)
  [ -n "$ip" ] && SCRAPE="$SCRAPE
        - job_name: $name
          scrape_interval: 15s
          metrics_path: $path
          static_configs: [{targets: ['$ip:$port']}]"
done
if [ -n "$VM" ]; then
  EXPORTERS="[otlphttp/vm, debug]"
  VM_EXPORTER="  otlphttp/vm:
    metrics_endpoint: http://$VM:8428/opentelemetry/v1/metrics
    tls: {insecure: true}"
else
  EXPORTERS="[debug]"
  VM_EXPORTER=""
fi
cat > /opt/lab/otel/config.new <<YAML
receivers:
  otlp:
    protocols:
      grpc: {endpoint: 0.0.0.0:4317}
      http: {endpoint: 0.0.0.0:4318}
  hostmetrics:
    collection_interval: 30s
    scrapers: {cpu: {}, memory: {}, load: {}}
  prometheus:
    config:
      scrape_configs:
        - job_name: otelcol
          scrape_interval: 15s
          static_configs: [{targets: ['127.0.0.1:8888']}]$SCRAPE
processors:
  batch: {}
connectors:
  spanmetrics: {}
exporters:
  debug: {verbosity: basic}
$VM_EXPORTER
extensions:
  health_check: {endpoint: 0.0.0.0:13133}
service:
  extensions: [health_check]
  telemetry:
    metrics:
      readers:
        - pull: {exporter: {prometheus: {host: 0.0.0.0, port: 8888}}}
  pipelines:
    traces:
      receivers: [otlp]
      processors: [batch]
      exporters: [spanmetrics, debug]
    metrics:
      receivers: [otlp, hostmetrics, prometheus, spanmetrics]
      processors: [batch]
      exporters: $EXPORTERS
YAML
if ! cmp -s /opt/lab/otel/config.new /opt/lab/otel/config.yaml || ! docker inspect otel >/dev/null 2>&1; then
  mv /opt/lab/otel/config.new /opt/lab/otel/config.yaml
  docker rm -f otel >/dev/null 2>&1 || true
  docker run -d --name otel --restart unless-stopped --network host \
    -v /opt/lab/otel/config.yaml:/etc/otelcol-contrib/config.yaml:ro "$IMAGE" >/dev/null
  echo "otel: config written (victoriametrics=${VM:-none})"
else
  rm -f /opt/lab/otel/config.new
fi
RENDER
sudo chmod 0755 /opt/lab/otel/render
lab_wire otel
lab_wait http://127.0.0.1:13133/ 120
