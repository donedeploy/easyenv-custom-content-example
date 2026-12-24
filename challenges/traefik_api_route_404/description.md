The orders API runs on this machine on port 9100 and answers
`curl localhost:9100/orders`. It is published through Traefik as `/api`:
`curl localhost/api/orders` should reach it as `/orders`. It answers 404.

Fix the route. It is defined in `~/proxy/api.yaml`, which Traefik reads live
(no restart needed). The Traefik dashboard is on port 8080.

Do not move the API, and keep it behind `/api`.
