Three faults in api.yaml: the rule matches `/apis` instead of `/api`, the
strip-prefix middleware is defined but not attached to the router, and the
service points at port 9010 instead of 9100. A strong candidate reads the
dashboard's router and service status rather than guessing.
