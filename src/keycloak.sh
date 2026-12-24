IMAGE=quay.io/keycloak/keycloak:26.8.4
lab_install_helpers
lab_pull "$IMAGE"
sudo install -d -m 0755 /opt/lab/keycloak/import
# One realm for the lab: a confidential client for services (client
# credentials) and one person. Imported on every start, skipped when the realm
# is already there.
sudo tee /opt/lab/keycloak/import/platform-realm.json >/dev/null <<'JSON'
{
  "realm": "platform",
  "enabled": true,
  "clients": [
    {
      "clientId": "lab-service",
      "enabled": true,
      "publicClient": false,
      "secret": "lab-service-secret",
      "serviceAccountsEnabled": true,
      "standardFlowEnabled": false,
      "directAccessGrantsEnabled": false
    },
    {
      "clientId": "lab-web",
      "enabled": true,
      "publicClient": true,
      "redirectUris": ["*"],
      "webOrigins": ["*"],
      "standardFlowEnabled": true,
      "directAccessGrantsEnabled": true
    }
  ],
  "users": [
    {
      "username": "dev",
      "enabled": true,
      "email": "dev@platform.lab",
      "emailVerified": true,
      "firstName": "Dev",
      "lastName": "Lab",
      "credentials": [{"type": "password", "value": "dev", "temporary": false}]
    }
  ]
}
JSON
sudo tee /opt/lab/keycloak/render >/dev/null <<'RENDER'
#!/bin/bash
# Keycloak under /auth, so Traefik can put it on the lab's one address.
# Traces go to the collector once there is one.
set -u
IMAGE=quay.io/keycloak/keycloak:26.8.4
OTEL=$(/opt/lab/bin/sibling otel || true)
STATE="otel=${OTEL:-none}"
if [ "$STATE" != "$(cat /opt/lab/keycloak/state 2>/dev/null)" ] || ! docker inspect keycloak >/dev/null 2>&1; then
  echo "$STATE" > /opt/lab/keycloak/state
  TRACING="--tracing-enabled=false"
  [ -n "$OTEL" ] && TRACING="--tracing-enabled=true --tracing-endpoint=http://$OTEL:4317"
  docker rm -f keycloak >/dev/null 2>&1 || true
  # shellcheck disable=SC2086
  docker run -d --name keycloak --restart unless-stopped --network host \
    -e KC_BOOTSTRAP_ADMIN_USERNAME=admin -e KC_BOOTSTRAP_ADMIN_PASSWORD=admin \
    -v /opt/lab/keycloak/import:/opt/keycloak/data/import:ro "$IMAGE" \
    start-dev --import-realm --http-port=8080 --http-relative-path=/auth \
    --hostname-strict=false --proxy-headers=xforwarded \
    --health-enabled=true --metrics-enabled=true $TRACING >/dev/null
  echo "keycloak: started ($STATE)"
fi
RENDER
sudo chmod 0755 /opt/lab/keycloak/render
lab_wire keycloak
lab_wait http://127.0.0.1:9000/auth/health/ready 420
echo "Keycloak: http://$(hostname -I | awk '{print $1}'):8080/auth  (admin/admin, realm platform)"
