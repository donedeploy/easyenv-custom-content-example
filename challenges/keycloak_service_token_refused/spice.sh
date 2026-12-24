#!/bin/bash
set -euo pipefail
sudo systemctl disable --now lab-keycloak-wire.timer >/dev/null 2>&1 || true
KC() { sudo docker exec keycloak /opt/keycloak/bin/kcadm.sh "$@"; }
for _ in $(seq 1 60); do
  curl -sf localhost:9000/auth/health/ready >/dev/null && break
  sleep 5
done
KC config credentials --server http://localhost:8080/auth --realm master --user admin --password admin >/dev/null
KC create realms -s realm=shop -s enabled=true >/dev/null
KC create clients -r shop -s clientId=orders-service -s publicClient=false \
  -s secret=orders-2026-current -s serviceAccountsEnabled=false \
  -s standardFlowEnabled=false -s directAccessGrantsEnabled=false >/dev/null
mkdir -p /home/easyenv/orders
cat > /home/easyenv/orders/.env <<'ENV'
KEYCLOAK_URL=http://127.0.0.1:8080/auth
KEYCLOAK_REALM=shop
CLIENT_ID=orders-service
CLIENT_SECRET=orders-2025-rotated-out
ENV
cat > /home/easyenv/orders/get-token.sh <<'SH'
#!/bin/bash
# What the orders service does at start: a token with the client credentials grant.
set -a; . "$(dirname "$0")/.env"; set +a
curl -s "$KEYCLOAK_URL/realms/$KEYCLOAK_REALM/protocol/openid-connect/token" \
  -d grant_type=client_credentials -d client_id="$CLIENT_ID" -d client_secret="$CLIENT_SECRET"
echo
SH
chmod +x /home/easyenv/orders/get-token.sh
