#!/usr/bin/env bash
# The test cases. Runs as an unprivileged user inside the test container.
set -uo pipefail
export BAO_ADDR=http://127.0.0.1:8200 BAO_SECRET_MOUNT=secret BAO_SECRET_PATH=users/alice/github
GOOD=correct-horse BAD=wrong-password
GH_STATE="$HOME/.fake-gh-token"
fail=0

admin() { BAO_TOKEN=root bao "$@"; }
login() { python3 /tests/browser.py secrets-gh-login "$@"; }

# expect <what> <command...> — the command must succeed.
expect() {
  local what="$1"; shift
  if "$@"; then echo "  ok    $what"; else echo "  FAIL  $what"; fail=1; fi
}
# run <name> <expected exit: 0|nonzero> <command...> — output is kept in $out.
run() {
  local name="$1" want="$2" code; shift 2
  echo; echo "== $name"
  out="$("$@" 2>&1)"; code=$?
  sed -E 's/^/   | /; s/(client_id|nonce|state|code_challenge)=[^& ]+/\1=…/g' <<<"$out"
  if [ "$want" = 0 ]; then expect "exit 0 (got $code)" [ "$code" -eq 0 ]
  else expect "non-zero exit (got $code)" [ "$code" -ne 0 ]; fi
  # Whatever happened, the OpenBao token of the run must be gone: only root's is left.
  expect "login token revoked" [ "$(admin list -format=json auth/token/accessors | jq length)" -eq 1 ]
  expect "no ~/.vault-token" [ ! -e "$HOME/.vault-token" ]
}
has() { grep -qF -- "$1" <<<"$out"; }

run "--auto while gh is logged out: hint, never blocks" 0 secrets-gh-login --auto
expect "prints the hint" has "Run 'secrets-gh-login'"

run "no terminal: refuses" nonzero bash -c 'secrets-gh-login </dev/null'
expect "says why" has "run it in a terminal"

IDP_PASSWORDS=$GOOD run "sign-in with nothing stored yet" nonzero login
expect "shows OpenBao's error" has "No value found"
expect "gh not logged in" [ ! -s "$GH_STATE" ]

TOKEN_INPUT=ghp_test_one IDP_PASSWORDS=$GOOD run "--store: sign in, store a token, log gh in" 0 login --store
expect "gh received the token" [ "$(cat "$GH_STATE" 2>/dev/null)" = ghp_test_one ]
expect "token is in OpenBao" [ "$(admin kv get -mount=secret -field=token users/alice/github)" = ghp_test_one ]

rm -f "$GH_STATE"
IDP_PASSWORDS=$BAD,$GOOD run "wrong password, then the right one" 0 login
expect "identity provider rejected the first" has "rejected the login"
expect "gh received the stored token" [ "$(cat "$GH_STATE" 2>/dev/null)" = ghp_test_one ]

run "--auto while gh is logged in: silent" 0 secrets-gh-login --auto
expect "prints nothing" [ -z "$out" ]

rm -f "$GH_STATE"
IDP_PASSWORDS=$BAD run "only a wrong password: no sign-in" nonzero login
expect "gh not logged in" [ ! -s "$GH_STATE" ]

IDP_PASSWORDS=$GOOD BAO_SECRET_PATH=users/bob/github run "another user's path is denied by the policy" nonzero login
expect "shows permission denied" has "permission denied"
expect "gh not logged in" [ ! -s "$GH_STATE" ]

IDP_PASSWORDS=$GOOD BAO_OIDC_PORT=8251 run "callback port not registered at the identity provider" nonzero login
expect "identity provider refuses the redirect" has "redirect_uri"

echo
if [ "$fail" = 0 ]; then echo "All openbao-secrets sign-in tests passed."; else echo "Some openbao-secrets sign-in tests FAILED."; fi
exit "$fail"
