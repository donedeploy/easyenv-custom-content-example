The route as given cannot attach, for three reasons, each named in the
HTTPRoute's status conditions:

1. Its parentRef is `lab-gw`; the gateway is `lab` in namespace `lab`.
2. It lives in namespace `shop`, and the listener admits routes only from its
   own namespace (`allowedRoutes.namespaces.from: Same`). The brief forbids
   changing the listener, so the route has to live in `lab` and point at the
   `shop` service across namespaces, which Gateway API allows only with a
   ReferenceGrant in `shop` that lets HTTPRoutes from `lab` reference Services.
3. The backendRef port is 8081; the service listens on 80.

A strong candidate reads `kubectl get httproute -o yaml` (Accepted,
ResolvedRefs) instead of guessing, and does not widen the listener.
