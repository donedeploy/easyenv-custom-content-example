The exporter is `otlphttp` but its `metrics_endpoint` is VictoriaMetrics'
Prometheus remote-write path (`/api/v1/write`), which does not take OTLP, so
every export is rejected (400) and the collector only logs it. The fix is
`http://127.0.0.1:8428/opentelemetry/v1/metrics` (or switching to a
`prometheusremotewrite` exporter on `/api/v1/write`). A good candidate reads the
collector's log first, not the config. Restarting VictoriaMetrics or the
collector alone changes nothing.
