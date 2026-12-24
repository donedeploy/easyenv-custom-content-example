#!/bin/bash
set -euo pipefail
IMAGE=otel/opentelemetry-collector-contrib:0.167.0
mkdir -p /home/easyenv/collector
cat > /home/easyenv/collector/config.yaml <<'YAML'
receivers:
  prometheus:
    config:
      scrape_configs:
        - job_name: otelcol
          scrape_interval: 10s
          static_configs: [{targets: ['127.0.0.1:8888']}]
processors:
  batch: {}
exporters:
  otlphttp/victoriametrics:
    metrics_endpoint: http://127.0.0.1:8428/api/v1/write
    tls: {insecure: true}
service:
  telemetry:
    metrics:
      readers:
        - pull: {exporter: {prometheus: {host: 0.0.0.0, port: 8888}}}
  pipelines:
    metrics:
      receivers: [prometheus]
      processors: [batch]
      exporters: [otlphttp/victoriametrics]
YAML
sudo docker pull "$IMAGE" >/dev/null
sudo docker rm -f collector >/dev/null 2>&1 || true
sudo docker run -d --name collector --restart unless-stopped --network host \
  -v /home/easyenv/collector/config.yaml:/etc/otelcol-contrib/config.yaml:ro "$IMAGE" >/dev/null
