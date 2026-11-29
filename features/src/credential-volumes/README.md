# credential-volumes

Mounts the shared dever-labs credential volumes so each CLI is logged in once and stays logged in across every dever-labs devcontainer and every rebuild.

| Volume | Mount path | Log in with |
|--------|-----------|-------------|
| `dever-labs-gh-config` | `~/.config/gh` | `gh auth login` |
| `dever-labs-copilot` | `~/.copilot` | `copilot /login` |
| `dever-labs-claude` | `~/.claude` | `claude` (follow the prompts) |

Every dever-labs image already includes this feature. Add it yourself only on a different base image:

```jsonc
"features": {
  "ghcr.io/dever-labs/devcontainers/features/credential-volumes:1": {}
}
```

The mounts target `/home/vscode` (feature mounts can't follow `remoteUser`), so use the feature on images whose `remoteUser` is `vscode`. The mount points are created owned by `vscode`, so a newly created volume is writable without a `chown`. A volume that an older image created root-owned is handed back to `vscode` at container start (`credential-volumes-fix-owner`, using passwordless `sudo`).

## Trusted repositories only

The volumes are shared by every container that uses them, so any repo you open with a dever-labs image can read your gh, Copilot and Claude logins. That includes its setup scripts, its dependencies, and an agent running without permission prompts. Only open repositories you trust with these images, as [Anthropic's dev container guidance](https://code.claude.com/docs/en/devcontainer) also advises. If you suspect a login leaked, revoke it with the provider and remove the volumes (see [Resetting credentials](../../../docs/github-auth.md#resetting-credentials)).

## Claude Code

The feature sets `CLAUDE_CONFIG_DIR=/home/vscode/.claude`, the setup [Anthropic documents](https://code.claude.com/docs/en/devcontainer#persist-authentication-and-settings-across-rebuilds) for persisting Claude Code in a dev container. Claude Code then keeps everything in the volume: its login, settings and history, and also `.claude.json` (account, onboarding state, folder trust, user-scoped MCP servers), which otherwise sits in the home directory and is lost on rebuild.

When the setting is first applied, Claude Code doesn't find its old `~/.claude.json` and runs first-launch setup once. Containers running Claude at the same time share that state; if two of them refresh an expired login at the same moment, one may need to log in again.

## GitHub Codespaces

Named volumes don't carry over between codespaces, so each new codespace starts logged out. To stay logged in to Claude Code, store a `CLAUDE_CODE_OAUTH_TOKEN` from `claude setup-token` as a [Codespaces secret](https://docs.github.com/en/codespaces/managing-your-codespaces/managing-your-account-specific-secrets-for-github-codespaces); Codespaces provides `GITHUB_TOKEN` for `gh` itself.
