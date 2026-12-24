The shop runs in the namespace `shop` of this machine's cluster, behind the
service `shop`. It is meant to be published on the cluster's Gateway API
gateway (kgateway, port 8080) at `/shop`. `curl localhost:8080/shop` answers
404.

Make `/shop` on port 8080 reach the shop. The route is `~/shop/route.yaml`;
apply it with `kubectl apply -f ~/shop/route.yaml`.

The gateway is shared: do not change `lab/lab`'s listeners or the shop's service.
