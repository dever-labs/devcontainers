# openbao-secrets (optional)

Installs the [OpenBao](https://openbao.org) CLI (`bao`, sha256-verified) and `secrets-gh-login`, which logs `gh` in with a GitHub token read from your own OpenBao/Vault server.

Opt-in and generic: no image includes it, and it has no built-in server, role or path. Configure it from your own `devcontainer.json`:

```jsonc
{
  "features": {
    "ghcr.io/dever-labs/devcontainers/features/openbao-secrets:2": {}
  },
  "remoteEnv": {
    "BAO_ADDR": "https://vault.example.com",
    "BAO_OIDC_ROLE": "devcontainers",
    "BAO_SECRET_MOUNT": "secret",
    "BAO_SECRET_PATH": "users/me/github"
  }
}
```

Optional: `BAO_SECRET_FIELD` (default `token`), `BAO_OIDC_MOUNT` (default `oidc`), `BAO_OIDC_PORT` (local callback port, default `8250`). Without `BAO_OIDC_ROLE` the auth method's `default_role` is used.

## How sign-in works

- `secrets-gh-login` runs `bao login -method=oidc` in client callback mode. The CLI listens on `localhost:8250` in the container and prints a link. Open it (Ctrl/Cmd-click in the VS Code terminal) to reach your identity provider, which sends you back to that port; VS Code forwards it from the container.
- If you're already signed in to the identity provider in that browser, this is a redirect without a password prompt. That's what makes sign-in "once": the session lives in your browser, not in the container.
- The OpenBao token is printed straight into the script (`-token-only`). It never reaches a token helper or `~/.vault-token`, and it's revoked when the script ends. No identity-provider token is requested or kept.
- At container start (`postStartCommand`), `secrets-gh-login --auto` never prompts and never blocks. If `gh` isn't logged in, it tells you to run `secrets-gh-login`.
- `secrets-gh-login --store` saves a new GitHub token first. `bao kv put` replaces the whole secret, so use a dedicated path.

**Where it works:** anywhere the editor forwards `localhost` ports from the container to your machine, such as VS Code desktop, including desktop attached to a Codespace. The browser editor in Codespaces can't receive the callback. The port has to be free on your machine too: if `8250` is taken there, the editor forwards to a different port and the redirect misses it, so set `BAO_OIDC_PORT` to a free one and register that port's redirect URI at the identity provider (below).

**Deliberately not supported:** the device-code flow and OpenBao's `callbackmode=direct`/`device`. In those flows a login started by one person can be completed by another, which is how sign-ins get phished. They aren't needed when the browser is on the same machine as the editor.

**The GitHub token:** `gh auth login` stores it where `gh` keeps its credentials. Without a keyring that's `~/.config/gh/hosts.yml`, in plaintext. In the dever-labs images that folder is the `dever-labs-gh-config` volume, shared between containers (mounted by the `gh-volume` feature, which every image includes, and by `local-ai`), so every container using that volume can read the token. Use a fine-grained token with short expiry, scoped to what you need in containers.

## Server prerequisites (yours to set up)

- The OIDC auth method enabled in OpenBao (`bao auth enable oidc`), configured with your identity provider.
- A role (`BAO_OIDC_ROLE`, or the method's `default_role`):
  - `allowed_redirect_uris` must include `http://localhost:8250/oidc/callback`. OpenBao (checked with 2.7.2) accepts any port for a `localhost` redirect, so changing `BAO_OIDC_PORT` needs no change to the role, only at the identity provider;
  - a short `token_ttl`;
  - a policy that lets each user read and write only their own secret path. Use a policy templated on the login alias, e.g. `secret/data/users/{{identity.entity.aliases.<accessor>.name}}/github`, where `<accessor>` is the OIDC mount's accessor from `bao auth list` and the alias name is the role's `user_claim`. Don't template on `identity.entity.name`: OpenBao generates that name, so nobody knows their own path.
- The OIDC client at the identity provider: the standard (authorization code) flow, with `http://localhost:8250/oidc/callback` as a valid redirect URI. That's the CLI's callback in the container, not a URL on the OpenBao server. Identity providers match the port exactly (Keycloak does), so a different `BAO_OIDC_PORT` needs its own redirect URI there. No device-code grant.

## Testing

`tests/openbao-secrets/run.sh` (from the repository root, needs only Docker) signs in end to end: it installs the feature in a throwaway container, starts a dev-mode OpenBao and a Keycloak with a test realm next to it, and drives Keycloak's real login page. CI runs it on every pull request that touches the feature. It doesn't cover the editor's port forwarding to a browser on your machine.

## Upgrading from 1.x

1.x signed in with the device-code flow against the identity provider directly, and kept a refresh token in the shared `dever-labs-bao-session` volume. 2.x drops both:

- `OIDC_ISSUER`, `OIDC_CLIENT_ID`, `OIDC_SCOPE`, `BAO_JWT_ROLE` and `BAO_JWT_MOUNT` are no longer read. Set `BAO_OIDC_ROLE`, plus `BAO_OIDC_MOUNT` if your OIDC method isn't at `oidc`.
- The server needs an OIDC role (above) instead of a JWT role.
- Remove the old volume, which still holds a refresh token, by revoking that session at the identity provider and running `docker volume rm dever-labs-bao-session`.
