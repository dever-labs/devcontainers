# codex-volume

Mounts the shared `dever-labs-codex` volume at `~/.codex`, so Codex is logged in once (`codex login`) and stays logged in across every dever-labs devcontainer and every rebuild. Only that directory is persisted; the rest of the home directory still comes fresh from the image.

Every dever-labs image already includes this feature. Add it yourself only on a different base image:

```jsonc
"features": {
  "ghcr.io/dever-labs/devcontainers/features/codex-volume:1": {}
}
```

The mount target is fixed to `/home/vscode` (feature mounts can't follow `remoteUser`), so the image needs a `vscode` user (the build fails without one) and `remoteUser` `vscode`. The mount point is created owned by `vscode` and readable only by it, so a new volume is writable without a `chown`. If an older volume is root-owned, run `sudo chown -R vscode:vscode ~/.codex` once.

`~/.codex` also holds Codex's `config.toml`, `AGENTS.md`, custom agents and history, so these are shared by every container too. Settings that should come from an image belong in Codex's system locations (`/etc/codex/config.toml`, `/etc/codex/skills`), which the volume doesn't cover.

**Trusted repositories only.** The volume is shared by every container that mounts it, so any repo you open with it (its setup scripts, its dependencies, an agent running without permission prompts) can read the login, and the Codex session history of every other repo you used it in. If you suspect a login leaked, revoke it with the provider and remove the volume ([Resetting credentials](../../../docs/github-auth.md#resetting-credentials)).

## GitHub Codespaces

Named volumes don't carry over between codespaces, so each new codespace starts logged out. Store an `OPENAI_API_KEY` as a [Codespaces secret](https://docs.github.com/en/codespaces/managing-your-codespaces/managing-your-account-specific-secrets-for-github-codespaces) and run `codex login --with-api-key` with it, or log in again in each codespace.
