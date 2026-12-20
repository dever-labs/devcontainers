#!/usr/bin/env bash
# End-to-end test of the openbao-secrets feature: a real sign-in through
# Keycloak's login page against a dev-mode OpenBao. Everything is throwaway and
# local: two containers, removed afterwards. Needs only Docker.
#
#   tests/openbao-secrets/run.sh
set -euo pipefail

UBUNTU_IMAGE="ubuntu:24.04"
KEYCLOAK_IMAGE="quay.io/keycloak/keycloak:26.0"

HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
TEST="openbao-secrets-test-$$"
IDP="${TEST}-keycloak"
STAGE="$(mktemp -d)"
cleanup() { docker rm -f "$TEST" "$IDP" >/dev/null 2>&1 || true; rm -rf "$STAGE"; }
trap cleanup EXIT

# Files are copied in rather than bind-mounted, so this also works where the
# Docker daemon can't see this filesystem (inside a devcontainer).
docker create --name "$TEST" "$UBUNTU_IMAGE" bash /tests/in-container.sh >/dev/null
docker cp -q "$REPO/features/src/openbao-secrets" "$TEST:/feature"
docker cp -q "$HERE" "$TEST:/tests"
docker start "$TEST" >/dev/null

# Keycloak shares the test container's network, so both see it as localhost:8080,
# just as the browser and the container do through a forwarded port.
mkdir "$STAGE/import" && cp "$HERE/realm.json" "$STAGE/import/"
docker create --name "$IDP" --network "container:$TEST" "$KEYCLOAK_IMAGE" start-dev --import-realm >/dev/null
docker cp -q "$STAGE/import" "$IDP:/opt/keycloak/data/"
docker start "$IDP" >/dev/null

code="$(docker wait "$TEST")"
docker logs "$TEST" 2>&1
if [ "$code" != 0 ]; then
  echo "--- Keycloak log (tail) ---"; docker logs "$IDP" 2>&1 | tail -30
fi
exit "$code"
