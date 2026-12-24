An OpenTelemetry Collector runs on this machine next to VictoriaMetrics. It is
meant to send its own metrics (`otelcol_*`) to VictoriaMetrics, but
VictoriaMetrics has none of them.

Make the collector's metrics arrive in VictoriaMetrics. Its config is
`~/collector/config.yaml`; after a change, restart it with
`sudo docker restart collector`.

Done when `otelcol_*` series can be queried from VictoriaMetrics on port 8428.
