#!/usr/bin/env bash
# The checks. Runs as vscode inside the built image, without network, so no real model
# server on the host can be picked up. EXPECTED_AIDER is the version pinned in install.sh.
set -uo pipefail
fail=0
CODEX_DIR="$HOME/.codex"
GENERATED='# Codex config — written by ai-connect'

expect() {
  local what="$1"; shift
  if "$@"; then echo "  ok    $what"; else echo "  FAIL  $what"; fail=1; fi
}
section() { echo; echo "== $*"; }
has() { grep -qF -- "$1" <<<"$out"; }

section "install"
out="$(aider --version 2>&1)"
expect "aider is ${EXPECTED_AIDER} (got: ${out})" has "$EXPECTED_AIDER"
expect "aider runs on Python below 3.13 ($(/opt/aider/bin/python --version 2>&1))" \
  /opt/aider/bin/python -c 'import sys; sys.exit(not sys.version_info[:2] < (3, 13))'
for cli in codex claude copilot ai-connect; do
  expect "$cli on PATH" bash -c "command -v $cli >/dev/null"
done

section "no model server, old generated config.toml in the volume"
mkdir -p "$CODEX_DIR"
printf '%s\nmodel = "x"\nmodel_provider = "host-ai"\n' "$GENERATED" > "$CODEX_DIR/config.toml"
out="$(ai-connect 2>&1)"; code=$?
sed 's/^/   | /' <<<"$out"
expect "exit 0 (got $code)" [ "$code" -eq 0 ]
expect "generated config.toml removed" [ ! -e "$CODEX_DIR/config.toml" ]
expect "no profile written without a backend" [ ! -e "$CODEX_DIR/local.config.toml" ]

section "model 'none', old generated config.toml in the volume"
printf '%s\nmodel = "x"\n' "$GENERATED" > "$CODEX_DIR/config.toml"
# /etc/local-ai/model is root-owned; the image has passwordless sudo.
model="$(cat /etc/local-ai/model)"
echo none | sudo tee /etc/local-ai/model >/dev/null 2>&1
out="$(ai-connect 2>&1)"; code=$?
echo "$model" | sudo tee /etc/local-ai/model >/dev/null 2>&1
expect "exit 0 (got $code)" [ "$code" -eq 0 ]
expect "generated config.toml removed" [ ! -e "$CODEX_DIR/config.toml" ]

section "model server running, the user's own config.toml"
printf 'model = "my-own-model"\n' > "$CODEX_DIR/config.toml"
/usr/bin/python3 /tests/fake-ollama.py "$model" "$(cat /etc/local-ai/autocomplete-model)" &
server=$!
for _ in $(seq 50); do curl -sf http://127.0.0.1:11434/api/tags >/dev/null && break; sleep 0.1; done
out="$(OLLAMA_HOST=http://127.0.0.1:11434 ai-connect 2>&1)"; code=$?
sed 's/^/   | /' <<<"$out"
expect "exit 0 (got $code)" [ "$code" -eq 0 ]
expect "the user's config.toml is untouched" [ "$(cat "$CODEX_DIR/config.toml")" = 'model = "my-own-model"' ]
expect "local profile written" grep -q 'model_provider = "host-ai"' "$CODEX_DIR/local.config.toml"
expect "profile points at the model server" grep -q 'base_url = "http://127.0.0.1:11434/v1"' "$CODEX_DIR/local.config.toml"
expect "Aider config written" grep -q "model: ollama/${model}" "$HOME/.aider.conf.yml"
expect "Continue config written" [ -s "$HOME/.continue/config.json" ]

section "Codex picks the profile up only when asked"
rm -f "$CODEX_DIR/config.toml"
out="$(timeout 60 codex --profile local exec --skip-git-repo-check hi </dev/null 2>&1)"
expect "codex --profile local uses the host model" has "provider: host-ai"
out="$(timeout 60 codex exec --skip-git-repo-check hi </dev/null 2>&1)"
expect "plain codex doesn't" bash -c '! grep -qF "provider: host-ai" <<<"$1"' _ "$out"
kill "$server" 2>/dev/null

echo
if [ "$fail" = 0 ]; then echo "All local-ai tests passed."; else echo "Some local-ai tests FAILED."; fi
exit "$fail"
