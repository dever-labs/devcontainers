#!/usr/bin/env bash
# Smoke test for a built devcontainer image: verifies the expected tools are on PATH.
# Usage: smoke-test.sh <image-name>   (e.g. dotnet-dev)
set -uo pipefail

IMAGE="${1:?usage: smoke-test.sh <image-name>}"

common=(git gh node npm copilot claude make devx)
cluster=(docker kubectl helm k3d k3d-cluster-init)

case "$IMAGE" in
  dotnet-dev)   tools=("${common[@]}" "${cluster[@]}" dotnet) ;;
  go-dev)       tools=("${common[@]}" "${cluster[@]}" go) ;;
  rust-dev)     tools=("${common[@]}" "${cluster[@]}" cargo rustc rustfmt clippy-driver) ;;
  python-dev)   tools=("${common[@]}" "${cluster[@]}" python3 pip3) ;;
  frontend-dev) tools=("${common[@]}" "${cluster[@]}") ;;
  node-dev)     tools=("${common[@]}" "${cluster[@]}") ;;
  infra-dev)    tools=("${common[@]}" "${cluster[@]}" terraform az aws gcloud argocd flux hcloud kustomize k9s kubectl-oidc_login yamllint) ;;
  flutter-dev)  tools=("${common[@]}" flutter dart) ;;
  *) echo "Unknown image: $IMAGE" >&2; exit 2 ;;
esac

fail=0
for t in "${tools[@]}"; do
  if command -v "$t" >/dev/null 2>&1; then
    echo "ok   $t -> $(command -v "$t")"
  else
    echo "FAIL $t not found on PATH" >&2
    fail=1
  fi
done

if [ ! -f /etc/agent-personas/agents/security.agent.md ]; then
  echo "FAIL agent personas not installed" >&2
  fail=1
fi

# Shared credential volumes (credential-volumes feature): the mount points must be owned by
# vscode, so a freshly created volume is writable by the CLIs that store logins in it.
list=/usr/local/share/credential-volumes/mount-points
if [ -s "$list" ]; then
  while read -r rel; do
    d="/home/vscode/$rel"
    owner=$(stat -c %U "$d" 2>/dev/null)
    if [ "$owner" = vscode ]; then
      echo "ok   $d owned by vscode"
    else
      echo "FAIL $d owned by '${owner:-missing}', expected vscode" >&2
      fail=1
    fi
  done < "$list"
else
  echo "FAIL credential-volumes not installed ($list missing)" >&2
  fail=1
fi
if [ "${CLAUDE_CONFIG_DIR:-}" = /home/vscode/.claude ]; then
  echo "ok   CLAUDE_CONFIG_DIR=$CLAUDE_CONFIG_DIR"
else
  echo "FAIL CLAUDE_CONFIG_DIR is '${CLAUDE_CONFIG_DIR:-}', expected /home/vscode/.claude" >&2
  fail=1
fi

exit $fail
