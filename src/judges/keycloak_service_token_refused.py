check("orders-service of shop gets a token with the client credentials grant",
      'set -a; . /home/easyenv/orders/.env; set +a; '
      'test "$CLIENT_ID" = orders-service || { echo "CLIENT_ID is $CLIENT_ID"; exit 1; }; '
      'test "$KEYCLOAK_REALM" = shop || { echo "KEYCLOAK_REALM is $KEYCLOAK_REALM"; exit 1; }; '
      'curl -s -m 20 "$KEYCLOAK_URL/realms/$KEYCLOAK_REALM/protocol/openid-connect/token" '
      '-d grant_type=client_credentials -d client_id="$CLIENT_ID" -d client_secret="$CLIENT_SECRET"',
      lambda rc, out: "access_token" in out, root=True)
check("orders-service is still a confidential client",
      "docker exec keycloak /opt/keycloak/bin/kcadm.sh config credentials --server http://localhost:8080/auth "
      "--realm master --user admin --password admin >/dev/null && "
      "docker exec keycloak /opt/keycloak/bin/kcadm.sh get clients -r shop -q clientId=orders-service --fields publicClient",
      lambda rc, out: '"publicClient" : false' in out, root=True)
finish()
