Two faults. The client `orders-service` has service accounts turned off, so the
client credentials grant is `unauthorized_client`; and `~/orders/.env` carries
an old secret, so once that is fixed it is `invalid_client`. Fix: enable
"Service accounts roles" on the client, and put the client's current secret in
.env (or regenerate it and copy it). Making the client public, or using the
admin's password grant, is not a fix: the judge checks the client is still
confidential and the token is for the client's service account.
