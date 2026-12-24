#!/bin/bash
set -euo pipefail
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
K() { sudo env KUBECONFIG=$KUBECONFIG k3s kubectl "$@"; }
# The lab's demo routes stay; the LiteLLM wiring is not part of this machine.
sudo systemctl disable --now lab-kgateway-wire.timer >/dev/null 2>&1 || true
K apply -f - >/dev/null <<'YAML'
apiVersion: v1
kind: Namespace
metadata: {name: shop}
---
apiVersion: apps/v1
kind: Deployment
metadata: {name: shop, namespace: shop}
spec:
  replicas: 1
  selector: {matchLabels: {app: shop}}
  template:
    metadata: {labels: {app: shop}}
    spec:
      containers:
        - name: shop
          image: traefik/whoami:v1.11.0
          args: ["--name", "shop"]
          ports: [{containerPort: 80}]
---
apiVersion: v1
kind: Service
metadata: {name: shop, namespace: shop}
spec:
  selector: {app: shop}
  ports: [{port: 80, targetPort: 80}]
YAML
mkdir -p /home/easyenv/shop
cat > /home/easyenv/shop/route.yaml <<'YAML'
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: shop
  namespace: shop
spec:
  parentRefs:
    - name: lab-gw
  rules:
    - matches:
        - path: {type: PathPrefix, value: /shop}
      backendRefs:
        - name: shop
          port: 8081
YAML
K apply -f /home/easyenv/shop/route.yaml >/dev/null
K -n shop rollout status deploy/shop --timeout=300s >/dev/null
mkdir -p /home/easyenv/.kube
sudo cp /etc/rancher/k3s/k3s.yaml /home/easyenv/.kube/config
sudo chown -R easyenv: /home/easyenv/.kube
