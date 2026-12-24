KGATEWAY_VERSION=2.5.3
GATEWAY_API_VERSION=v1.7.0
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
K() { sudo env KUBECONFIG=$KUBECONFIG k3s kubectl "$@"; }
H() { sudo env KUBECONFIG=$KUBECONFIG helm "$@"; }
lab_install_helpers

echo "Waiting for the k3s node..."
for _ in $(seq 1 120); do
  grep -q ' Ready' <<<"$(K get nodes 2>/dev/null)" && break
  sleep 5
done
K get nodes

# k3s ships Traefik as its ingress, and Traefik's chart installs Gateway API
# CRDs of its own, older ones, owned by helm: applying v1.7.0 over them is a
# server-side apply conflict. Here kgateway is the gateway, so k3s's Traefik
# goes, and its CRDs with it (k3s removes a component it is told to disable).
if K -n kube-system get helmchart traefik >/dev/null 2>&1; then
  sudo install -d -m 0755 /etc/rancher/k3s/config.yaml.d
  echo 'disable+: [traefik]' | sudo tee /etc/rancher/k3s/config.yaml.d/90-lab-kgateway.yaml >/dev/null
  sudo systemctl restart k3s
  for _ in $(seq 1 60); do
    grep -q ' Ready' <<<"$(K get nodes 2>/dev/null)" && break
    sleep 5
  done
  for _ in $(seq 1 36); do
    K get crd gateways.gateway.networking.k8s.io >/dev/null 2>&1 || break
    sleep 5
  done
fi

# Gateway API (the version kgateway is tested against), then kgateway. Taken
# over by force if anything still holds the CRDs.
K apply --server-side --force-conflicts -f "https://github.com/kubernetes-sigs/gateway-api/releases/download/$GATEWAY_API_VERSION/standard-install.yaml" >/dev/null
H upgrade -i kgateway-crds oci://ghcr.io/kgateway-dev/charts/kgateway-crds --version "$KGATEWAY_VERSION" \
  -n kgateway-system --create-namespace --wait --timeout 10m >/dev/null
H upgrade -i kgateway oci://ghcr.io/kgateway-dev/charts/kgateway --version "$KGATEWAY_VERSION" \
  -n kgateway-system --wait --timeout 10m >/dev/null

sudo install -d -m 0755 /opt/lab/kgateway
sudo tee /opt/lab/kgateway/lab.yaml >/dev/null <<'YAML'
apiVersion: v1
kind: Namespace
metadata: {name: lab}
---
# One gateway, on port 8080 of the box (k3s servicelb puts a LoadBalancer
# service on the node's own address).
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata: {name: lab, namespace: lab}
spec:
  gatewayClassName: kgateway
  listeners:
    - name: http
      protocol: HTTP
      port: 8080
      allowedRoutes: {namespaces: {from: Same}}
---
apiVersion: apps/v1
kind: Deployment
metadata: {name: echo, namespace: lab}
spec:
  replicas: 1
  selector: {matchLabels: {app: echo}}
  template:
    metadata: {labels: {app: echo}}
    spec:
      containers:
        - name: echo
          image: traefik/whoami:v1.11.0
          ports: [{containerPort: 80}]
---
apiVersion: v1
kind: Service
metadata: {name: echo, namespace: lab}
spec:
  selector: {app: echo}
  ports: [{port: 80, targetPort: 80}]
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata: {name: echo, namespace: lab}
spec:
  parentRefs: [{name: lab}]
  rules:
    - matches: [{path: {type: PathPrefix, value: /whoami}}]
      backendRefs: [{name: echo, port: 80}]
---
# LiteLLM lives on another box of the lab: a service with no selector, and its
# address written into the EndpointSlice by /opt/lab/kgateway/render.
apiVersion: v1
kind: Service
metadata: {name: litellm, namespace: lab}
spec:
  ports: [{name: http, port: 4000, targetPort: 4000}]
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata: {name: llm, namespace: lab}
spec:
  parentRefs: [{name: lab}]
  rules:
    - matches: [{path: {type: PathPrefix, value: /v1}}]
      backendRefs: [{name: litellm, port: 4000}]
YAML
K apply -f /opt/lab/kgateway/lab.yaml >/dev/null

sudo tee /opt/lab/kgateway/render >/dev/null <<'RENDER'
#!/bin/bash
# Point the litellm service at the LiteLLM box of the lab, when there is one.
set -u
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
IP=$(/opt/lab/bin/sibling litellm || true)
[ "$IP" = "$(cat /opt/lab/kgateway/state 2>/dev/null)" ] && exit 0
if [ -n "$IP" ]; then ENDPOINTS="endpoints: [{addresses: ['$IP']}]"; else ENDPOINTS="endpoints: []"; fi
k3s kubectl apply -f - >/dev/null <<YAML && echo "$IP" > /opt/lab/kgateway/state
apiVersion: discovery.k8s.io/v1
kind: EndpointSlice
metadata:
  name: litellm-lab
  namespace: lab
  labels: {kubernetes.io/service-name: litellm}
addressType: IPv4
ports: [{name: http, port: 4000, protocol: TCP}]
$ENDPOINTS
YAML
echo "kgateway: litellm -> ${IP:-none}"
RENDER
sudo chmod 0755 /opt/lab/kgateway/render
lab_wire kgateway
K -n lab wait --for=condition=Programmed gateway/lab --timeout=300s || true
lab_wait http://127.0.0.1:8080/whoami 300
echo "kgateway: http://$(hostname -I | awk '{print $1}'):8080/whoami  and  /v1 -> LiteLLM"
