#!/usr/bin/env bash
# Test of the local-ai feature: builds it on top of the published python-dev image (the
# hard case: a newer Python first on PATH) and checks what it installs and what ai-connect
# writes, with and without a (fake) host model server. Throwaway and local.
# Needs Docker and the devcontainer CLI.
#
#   tests/local-ai/run.sh
set -euo pipefail

BASE_IMAGE="ghcr.io/dever-labs/devcontainers/python-dev:latest"

HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
IMAGE="local-ai-test:$$"
TEST="local-ai-test-$$"
STAGE="$(mktemp -d)"
cleanup() {
  docker rm -f "$TEST" >/dev/null 2>&1 || true
  docker rmi -f "$IMAGE" >/dev/null 2>&1 || true
  rm -rf "$STAGE"
}
trap cleanup EXIT

# A consumer repo's devcontainer: a dever-labs image plus the in-repo local-ai feature.
mkdir -p "$STAGE/.devcontainer"
cp -r "$REPO/features/src/local-ai" "$STAGE/.devcontainer/local-ai"
cat > "$STAGE/.devcontainer/devcontainer.json" <<JSON
{ "image": "${BASE_IMAGE}", "features": { "./local-ai": {} } }
JSON
devcontainer build --workspace-folder "$STAGE" --image-name "$IMAGE" >"$STAGE/build.log" 2>&1 \
  || { tail -40 "$STAGE/build.log"; exit 1; }

EXPECTED_AIDER="$(sed -n 's/^AIDER_VERSION=//p' "$REPO/features/src/local-ai/install.sh")"

# Files are copied in rather than bind-mounted, so this also works where the Docker
# daemon can't see this filesystem (inside a devcontainer). No network: ai-connect must
# only ever find the fake model server.
docker create --name "$TEST" --network none --user vscode -e "EXPECTED_AIDER=$EXPECTED_AIDER" \
  "$IMAGE" bash /tests/checks.sh >/dev/null
docker cp -q "$HERE" "$TEST:/tests"
docker start "$TEST" >/dev/null
code="$(docker wait "$TEST")"
docker logs "$TEST" 2>&1
exit "$code"
