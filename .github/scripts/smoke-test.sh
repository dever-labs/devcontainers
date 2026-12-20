#!/usr/bin/env bash
# Smoke test for a built devcontainer image: verifies the expected tools are on PATH.
# Usage: smoke-test.sh <image-name>   (e.g. dotnet-dev)
set -uo pipefail

IMAGE="${1:?usage: smoke-test.sh <image-name>}"

common=(git gh node npm copilot claude codex make devx agent-personas)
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

# The npm launchers can be on PATH even when their native packages are missing.
for cli in codex claude copilot; do
  if command -v "$cli" >/dev/null 2>&1 && ! "$cli" --version; then
    echo "FAIL $cli could not start" >&2
    fail=1
  fi
done

for f in /etc/agent-personas/agents/security.agent.md \
         /etc/agent-personas/rendered/copilot/security.agent.md \
         /etc/agent-personas/rendered/claude/security.md \
         /etc/agent-personas/rendered/codex/security.toml \
         /etc/agent-personas/rendered/skills/agent-personas-setup/SKILL.md; do
  if [ ! -f "$f" ]; then
    echo "FAIL agent persona missing: $f" >&2
    fail=1
  fi
done

# The Claude personas' Bash guard must block writes and allow reads.
guard() { printf '{"tool_input":{"command":"%s"}}' "$1" | agent-personas-guard 2>/dev/null; }
if ! guard 'git diff main' || guard 'rm -rf /tmp/x' || guard 'uniq a b' || guard 'sort -uo x a' \
   || guard 'sort --compress-program=sh a' || guard 'tree -R -H . .' || guard 'git -C sub diff' || guard 'cd sub'; then
  echo "FAIL agent-personas-guard not enforcing read-only" >&2
  fail=1
fi

# Login volumes (gh-volume, copilot-volume, claude-volume, codex-volume features): each mount point must be
# owned by vscode, so a freshly created volume is writable by the CLI that stores its login there.
for d in /home/vscode/.config/gh /home/vscode/.copilot /home/vscode/.claude /home/vscode/.codex; do
  owner=$(stat -c %U "$d" 2>/dev/null)
  if [ "$owner" = vscode ]; then
    echo "ok   $d owned by vscode"
  else
    echo "FAIL $d owned by '${owner:-missing}', expected vscode" >&2
    fail=1
  fi
done
if [ "${CLAUDE_CONFIG_DIR:-}" = /home/vscode/.claude ]; then
  echo "ok   CLAUDE_CONFIG_DIR=$CLAUDE_CONFIG_DIR"
else
  echo "FAIL CLAUDE_CONFIG_DIR is '${CLAUDE_CONFIG_DIR:-}', expected /home/vscode/.claude" >&2
  fail=1
fi

exit $fail
