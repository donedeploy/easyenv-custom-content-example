def series(rc, out):
    result = json.loads(out)["data"]["result"]
    return bool(result) and int(float(result[0]["value"][1])) > 0
check("VictoriaMetrics has the collector's own otelcol_ metrics",
      "curl -s -m 10 'http://127.0.0.1:8428/api/v1/query?query=count(%7B__name__%3D~%22otelcol_.*%22%7D)'",
      series, tries=9, delay=10)
finish()
