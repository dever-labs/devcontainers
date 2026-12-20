# GitHub CLI authentication

All dever-labs devcontainers share a single named Docker volume — `dever-labs-gh-config` — that persists `gh` credentials across container rebuilds and across every repo you work in.

## One-time setup

1. Open any dever-labs devcontainer (any repo, any image).
2. Inside the terminal, run:
   ```bash
   gh auth login
   ```
3. Follow the prompts (browser or token).
4. Done — every other dever-labs container now has your credentials automatically.

Do not forward a token from your host with `remoteEnv` / `localEnv:GITHUB_TOKEN`: when it expires it overrides the working credentials in the volume. To keep the token in your own OpenBao/Vault instead of typing it, add the optional [`openbao-secrets`](../features/src/openbao-secrets/README.md) feature and point it at your server with env vars. The images themselves stay independent of any secret store.

## How it works

The Docker volume `dever-labs-gh-config` is mounted to `~/.config/gh` inside every container. When `gh auth login` writes credentials to `~/.config/gh/hosts.yml`, they land in the shared volume. Any container that mounts the same volume reads those credentials on startup.

Docker named volumes are host-OS-agnostic — this works identically on **macOS**, **Linux**, and **Windows** (Docker Desktop or WSL2). There is no host path involved, so no OS-specific configuration is required.

## Copilot CLI

Every image also mounts a shared volume per AI CLI: `dever-labs-copilot` at `~/.copilot`, `dever-labs-claude` at `~/.claude` and `dever-labs-codex` at `~/.codex`. Log in once inside any container (`copilot /login`, `claude`, `codex login`) and the CLI stays authenticated in all of them. The `agent-personas` feature keeps its review agents in `~/.copilot` as well.

The images set `CLAUDE_CONFIG_DIR=/home/vscode/.claude`, so Claude Code's `.claude.json` (onboarding state, folder trust) is kept in the volume too and Claude doesn't repeat first-launch setup after a rebuild.

Because the volumes are shared, any repo opened with a dever-labs image can read these logins: only open repositories you trust. In GitHub Codespaces the volumes don't carry over between codespaces; see the [`claude-volume` README](../features/src/claude-volume/README.md#github-codespaces).

Each volume comes from its own feature (`gh-volume`, `copilot-volume`, `claude-volume`, `codex-volume`), which every dever-labs image includes, so repos on a dever-labs image inherit the mounts — don't repeat them. Repos on a different base image add the ones they need:

```jsonc
"features": {
  "ghcr.io/dever-labs/devcontainers/features/gh-volume:1": {},
  "ghcr.io/dever-labs/devcontainers/features/copilot-volume:1": {},
  "ghcr.io/dever-labs/devcontainers/features/claude-volume:1": {},
  "ghcr.io/dever-labs/devcontainers/features/codex-volume:1": {}
}
```

## AI agents

When running as a GitHub Copilot coding agent or similar automated environment, the platform provides `GITHUB_TOKEN` itself. The `gh` CLI treats this env var as the auth token (highest priority), so no manual login is needed for agents. Do not forward `GITHUB_TOKEN` from your host in `devcontainer.json`: when it expires it overrides the working credentials in the volume.

## Adding auth to a new service repo

Repos on a dever-labs image need nothing. On another base image, add the `gh-volume` feature (above), or for image-only devcontainers (no `docker-compose.yml`) add the mount yourself to `.devcontainer/devcontainer.json`:

```jsonc
{
  "mounts": [
    "source=dever-labs-gh-config,target=/home/vscode/.config/gh,type=volume"
  ]
}
```

> **Note:** Replace `/home/vscode` with `/home/<remoteUser>` if your devcontainer uses a different user.

For docker-compose devcontainers, add to `docker-compose.yml`:

```yaml
services:
  app:
    volumes:
      - dever-labs-gh-config:/home/vscode/.config/gh

volumes:
  dever-labs-gh-config:
    name: dever-labs-gh-config   # fixed name — no compose project prefix
```

## Resetting credentials

To clear stored credentials and start fresh:

```bash
docker volume rm dever-labs-gh-config      # gh
docker volume rm dever-labs-copilot        # Copilot CLI
docker volume rm dever-labs-claude         # Claude Code
docker volume rm dever-labs-codex          # Codex
```

Stop the containers that use a volume first. The next time you open a devcontainer, log in again (`gh auth login`, `copilot /login`, `claude`, `codex login`).
