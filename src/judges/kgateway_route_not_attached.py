check("/shop on the gateway reaches the shop",
      "curl -s -m 10 http://127.0.0.1:8080/shop",
      lambda rc, out: "Name: shop" in out, tries=6, delay=5)
check("the listener still admits routes from its own namespace only",
      "KUBECONFIG=/etc/rancher/k3s/k3s.yaml k3s kubectl -n lab get gateway lab "
      "-o jsonpath='{.spec.listeners[0].allowedRoutes.namespaces.from}'",
      lambda rc, out: out == "Same", root=True)
finish()
