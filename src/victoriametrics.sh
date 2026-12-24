IMAGE=victoriametrics/victoria-metrics:v1.159.0
lab_install_helpers
lab_pull "$IMAGE"
sudo install -d -m 0755 /opt/lab/victoriametrics/data
sudo docker rm -f victoriametrics >/dev/null 2>&1 || true
# Prometheus remote write, OTLP (/opentelemetry/v1/metrics) and the query API,
# all on 8428. It scrapes itself, so it has series before anything sends any.
sudo docker run -d --name victoriametrics --restart unless-stopped --network host \
  -v /opt/lab/victoriametrics/data:/storage "$IMAGE" \
  -storageDataPath=/storage -retentionPeriod=7d -selfScrapeInterval=15s -httpListenAddr=:8428
lab_wait http://127.0.0.1:8428/health 180
echo "VictoriaMetrics: http://$(hostname -I | awk '{print $1}'):8428/vmui"
