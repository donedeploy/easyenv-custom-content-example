The orders service authenticates to Keycloak with the OAuth2 client
credentials grant, as the client `orders-service` of the realm `shop`. Its
settings are in `~/orders/.env`, and `~/orders/get-token.sh` does exactly what
the service does. It is refused.

Make `~/orders/get-token.sh` get an access token. Keycloak runs on port 8080
under `/auth`; the admin console and `kcadm.sh` take admin/admin.

Keep the client confidential, and keep the service's settings in `~/orders/.env`.
