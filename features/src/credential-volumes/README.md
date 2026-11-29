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

The mount points are created owned by `vscode`, so a newly created volume is writable without a `chown`. A volume created root-owned by an older image is handed back to `vscode` at container start (`credential-volumes-fix-owner`, using passwordless `sudo`).

The mounts target `/home/vscode`, so they only help when the CLIs run as `vscode`. On an image without a `vscode` user the feature installs nothing but prints a warning.

## Claude Code

Only `~/.claude` (credentials, `settings.json`, agents, commands, history) is shared. Claude Code's `~/.claude.json` (per-project trust, onboarding state, user-scoped MCP servers) stays per container on purpose: Claude Code rewrites that file often, and sharing it would let containers running at the same time overwrite each other's changes. After a rebuild Claude Code is still logged in but asks again about its theme and folder trust. Keep the MCP servers a repo needs in its `.mcp.json`.

Containers running Claude at the same time still share everything under `~/.claude`, including the login. If two of them refresh an expired token at the same moment, one may need to log in again.
