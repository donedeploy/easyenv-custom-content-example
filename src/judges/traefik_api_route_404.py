check("/api/orders reaches the orders API through Traefik",
      "curl -s -m 10 http://127.0.0.1/api/orders",
      lambda rc, out: "orders-api" in out, tries=3, delay=5)
check("the orders API still answers on 9100",
      "curl -s -m 10 http://127.0.0.1:9100/orders",
      lambda rc, out: "orders-api" in out)
finish()
