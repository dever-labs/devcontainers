# claude-volume

Mounts the shared `dever-labs-claude` volume at `~/.claude`, so Claude Code is logged in once (`claude`) and stays logged in across every dever-labs devcontainer and every rebuild. Only that directory is persisted; the rest of the home directory still comes fresh from the image.

Every dever-labs image already includes this feature. Add it yourself only on a different base image:

```jsonc
"features": {
  "ghcr.io/dever-labs/devcontainers/features/claude-volume:1": {}
}
```

The mount target is fixed to `/home/vscode` (feature mounts can't follow `remoteUser`), so the image needs a `vscode` user (the build fails without one) and `remoteUser` `vscode`. The mount point is created owned by `vscode` and readable only by it, so a new volume is writable without a `chown`. A volume an older image created root-owned is fixed on its own if it is still empty (Docker re-applies the image's ownership to an empty volume); if one with contents is root-owned, run `sudo chown -R vscode:vscode ~/.claude` once.

**Trusted repositories only.** The volume is shared by every container that mounts it, so any repo you open with it (its setup scripts, its dependencies, an agent running without permission prompts) can read the login. If you suspect a login leaked, revoke it with the provider and remove the volume ([Resetting credentials](../../../docs/github-auth.md#resetting-credentials)).

## CLAUDE_CONFIG_DIR

The feature sets `CLAUDE_CONFIG_DIR=/home/vscode/.claude`, the setup [Anthropic documents](https://code.claude.com/docs/en/devcontainer#persist-authentication-and-settings-across-rebuilds) for persisting Claude Code in a dev container. Claude Code then keeps everything in the volume: its login, settings and history, and also `.claude.json` (account, onboarding state, folder trust, user-scoped MCP servers), which otherwise sits in the home directory and is lost on rebuild.

When the setting is first applied, Claude Code doesn't find its old `~/.claude.json` and runs first-launch setup once. Containers running Claude at the same time share that state; if two of them refresh an expired login at the same moment, one may need to log in again.

## GitHub Codespaces

Named volumes don't carry over between codespaces, so each new codespace starts logged out. To stay logged in, store a `CLAUDE_CODE_OAUTH_TOKEN` from `claude setup-token` as a [Codespaces secret](https://docs.github.com/en/codespaces/managing-your-codespaces/managing-your-account-specific-secrets-for-github-codespaces).
