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

The mount points are created owned by `vscode`, so a newly created volume is writable without a `chown`. At container start `credential-volumes-start` (the feature's `postStartCommand`):

- hands a volume that an older image created root-owned back to the remote user, using passwordless `sudo`;
- links the remote user's `~/.config/gh`, `~/.copilot` and `~/.claude` to the volumes when that user's home isn't `/home/vscode` (feature mounts can't follow `remoteUser`, so the volumes always mount under `/home/vscode`). A directory that already has contents is left alone, with a warning;
- keeps `~/.claude/ide` (Claude Code's IDE lock files) in `/tmp/claude-ide`, local to each container.

Don't run containers with different remote users on the same volumes at the same time: each hands the volumes to its own user at start.

## Claude Code

Only `~/.claude` (credentials, `settings.json`, agents, commands, history) is shared. Claude Code's `~/.claude.json` (per-project trust, onboarding state, user-scoped MCP servers) stays per container on purpose: Claude Code rewrites that file often, and sharing it would let containers running at the same time overwrite each other's changes. After a rebuild Claude Code is still logged in but asks again about its theme and folder trust. Keep the MCP servers a repo needs in its `.mcp.json`.

Containers running Claude at the same time still share the rest of `~/.claude`, including the login. If two of them refresh an expired token at the same moment, one may need to log in again.
