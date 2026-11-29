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

# Login volumes (gh-volume, copilot-volume, claude-volume features): each mount point must be
# owned by vscode, so a freshly created volume is writable by the CLI that stores its login there.
registry=/usr/local/share/dever-labs-volumes
for id in gh-volume copilot-volume claude-volume; do
  if [ ! -s "$registry/$id" ]; then
    echo "FAIL $id not installed ($registry/$id missing)" >&2
    fail=1
    continue
  fi
  d=$(cat "$registry/$id")
  owner=$(stat -c %U "$d" 2>/dev/null)
  if [ "$owner" = vscode ]; then
    echo "ok   $d owned by vscode"
  else
    echo "FAIL $d owned by '${owner:-missing}', expected vscode" >&2
    fail=1
  fi
done
# fix-volume-owner must hand a root-owned file inside a volume back to vscode (the repair for
# volumes created by older images); CI volumes are always new, so exercise it on a scratch dir.
scratch=$(mktemp -d)
touch "$scratch/hosts.yml"
sudo -n chown root:root "$scratch/hosts.yml"
fix-volume-owner "$scratch" >/dev/null
if [ "$(stat -c %U "$scratch/hosts.yml")" = vscode ]; then
  echo "ok   fix-volume-owner repairs root-owned files"
else
  echo "FAIL fix-volume-owner left $scratch/hosts.yml owned by $(stat -c %U "$scratch/hosts.yml")" >&2
  fail=1
fi
rm -rf "$scratch"

if [ "${CLAUDE_CONFIG_DIR:-}" = /home/vscode/.claude ]; then
  echo "ok   CLAUDE_CONFIG_DIR=$CLAUDE_CONFIG_DIR"
else
  echo "FAIL CLAUDE_CONFIG_DIR is '${CLAUDE_CONFIG_DIR:-}', expected /home/vscode/.claude" >&2
  fail=1
fi

exit $fail
