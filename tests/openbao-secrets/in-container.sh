#!/usr/bin/env bash
# Runs as root inside the test container: installs the feature with its real
# install.sh, starts a dev-mode OpenBao, points its OIDC method at the Keycloak
# sharing this container's network, then runs cases.sh as an unprivileged user.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

bash /feature/install.sh >/tmp/install.log 2>&1 || { cat /tmp/install.log; exit 1; }
tail -1 /tmp/install.log
apt-get update -qq && apt-get install -y -qq --no-install-recommends python3 jq >/dev/null
install -m 0755 /tests/fake-gh /usr/local/bin/gh
useradd -m tester

bao server -dev -dev-root-token-id=root -dev-listen-address=127.0.0.1:8200 >/tmp/bao.log 2>&1 &
export BAO_ADDR=http://127.0.0.1:8200 BAO_TOKEN=root
for _ in $(seq 60); do bao status >/dev/null 2>&1 && break; sleep 0.5; done

ISSUER=http://localhost:8080/realms/test
for _ in $(seq 180); do curl -fsS "$ISSUER/.well-known/openid-configuration" >/dev/null 2>&1 && break; sleep 1; done
curl -fsS "$ISSUER/.well-known/openid-configuration" >/dev/null || { echo "Keycloak didn't come up" >&2; exit 1; }

# The server side as the feature README describes it.
bao auth enable oidc >/dev/null
bao write auth/oidc/config oidc_discovery_url="$ISSUER" oidc_client_id=devcontainers \
  oidc_client_secret=test-only-secret default_role=devcontainers >/dev/null
ACCESSOR="$(bao auth list -format=json | jq -r '."oidc/".accessor')"
bao policy write own-github - >/dev/null <<POLICY
path "secret/data/users/{{identity.entity.aliases.${ACCESSOR}.name}}/github" {
  capabilities = ["create", "update", "read"]
}
POLICY
bao write auth/oidc/role/devcontainers user_claim=preferred_username oidc_scopes=profile \
  allowed_redirect_uris=http://localhost:8250/oidc/callback token_ttl=5m token_policies=own-github >/dev/null

runuser -u tester -- env HOME=/home/tester bash /tests/cases.sh
