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

The mount points are created owned by `vscode`, so a newly created volume is writable without a `chown`. The mounts target `/home/vscode`, so the image needs a `vscode` user.

## Claude Code

Only `~/.claude` (credentials, `settings.json`, agents, commands, history) is shared. Claude Code's `~/.claude.json` (per-project trust, onboarding state, per-project MCP servers) stays per container on purpose. Claude Code rewrites that file often, so sharing it between containers running at the same time would let one container overwrite the other's changes. After a rebuild Claude Code is still logged in but asks again about its theme and folder trust. User-scoped MCP servers live in `~/.claude.json` too, so keep MCP servers a repo needs in its `.mcp.json`.
