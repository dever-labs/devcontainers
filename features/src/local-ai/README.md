# local-ai

Every dever-labs image already includes **Codex CLI**, **GitHub Copilot CLI** and **Claude Code**. Enable this optional feature for **Aider**, **Continue.dev** and local model configuration for Aider, Continue and Codex.

Shared Docker volumes are included so sessions and credentials persist across container rebuilds — authenticate once, stay logged in.

## What's included

| Tool | What it does |
|------|-------------|
| [Aider](https://aider.chat) | AI pair programming in the terminal — edits your codebase from a chat interface |
| [Codex CLI](https://github.com/openai/codex) | OpenAI's terminal agent; gets a `local` profile for the host model (`codex --profile local`) |
| [GitHub Copilot CLI](https://githubnext.com/projects/copilot-cli) | GitHub Copilot in the terminal |
| [Claude Code](https://claude.ai/code) | Anthropic's agentic coding assistant |
| [Continue.dev](https://continue.dev) | VS Code extension for AI-assisted code completion and chat |

## Persistent sessions (shared volumes)

The feature mounts these volumes automatically. Only use them with trusted repositories because containers sharing the volumes can read the stored credentials.

| Volume | Mount path | Used by |
|--------|-----------|---------|
| `dever-labs-gh-config` | `~/.config/gh` | `gh` CLI + GitHub Copilot CLI |
| `dever-labs-copilot` | `~/.copilot` | GitHub Copilot CLI |
| `dever-labs-claude` | `~/.claude` | Claude Code |
| `dever-labs-codex` | `~/.codex` | Codex CLI |

```bash
# Run once inside any container — all containers with these volumes share the session
gh auth login
copilot /login
claude         # follow prompts
codex login     # follow prompts
```

## How it works

```
Host machine
└── Ollama (native process, port 11434)
    └── deepseek-r1:70b
         │
         │  HTTP API (host.docker.internal:11434)
         │
DevContainer
└── local-ai feature
    ├── Aider       ← ~/.aider.conf.yml
    ├── Codex CLI   ← ~/.codex/local.config.toml (profile)
    └── Continue    ← ~/.continue/config.json
```

**At image build time** (`install.sh`): Aider is installed into an isolated Python venv at `/opt/aider`. The installer keeps existing CLI versions and uses npm to install any missing CLIs on other Node.js images.

**At container start** (`ai-connect`): Detects the host inference backend — MLX-LM first (port 8080, Apple Silicon), then Ollama (port 11434). Pulls missing models in the background (Ollama only), writes configs for all tools. Automatically selects the right provider (`openai` vs `ollama`) for each tool based on what's running.

## Prerequisites

An AI inference backend must be running on the host before starting (or rebuilding) the devcontainer. `ai-connect` auto-detects which one is available.

### Option A — MLX-LM (Apple Silicon, recommended)

20-50% faster than Ollama on M-series Macs. Uses Apple's unified memory directly.

```bash
curl -fsSL https://raw.githubusercontent.com/dever-labs/devcontainers/main/scripts/mlx-setup | bash
```

Or with a specific model:
```bash
curl -fsSL https://raw.githubusercontent.com/dever-labs/devcontainers/main/scripts/mlx-setup | bash -s qwen3:32b
```

### Option B — Ollama (Linux / Windows / Intel Mac)

```bash
curl -fsSL https://raw.githubusercontent.com/dever-labs/devcontainers/main/scripts/ollama-setup | bash
```

> The feature auto-pulls missing models on container start (Ollama only), but the initial download can be several GB. Pre-pulling before first use avoids a slow first experience.

## Usage

Add to your project's `.devcontainer/devcontainer.json`:

```jsonc
{
  "image": "ghcr.io/dever-labs/devcontainers/dotnet-dev:latest",

  "features": {
    "ghcr.io/dever-labs/devcontainers/features/local-ai:1": {}
  }
}
```

The `:1` tag tracks the latest `1.x.x` release — you get updates automatically on every devcontainer rebuild without changing your config.

### Choosing a model

Two separate models can be configured — a reasoning model for Aider/chat and a fast model for tab completion:

```jsonc
"ghcr.io/dever-labs/devcontainers/features/local-ai:1": {
  "model": "deepseek-r1:70b",
  "autocomplete-model": "qwen2.5-coder:14b"
}
```

Set `autocomplete-model` to `none` to use the same model for both.

#### Model reference

| Model | RAM | Best for |
|---|---|---|
| `qwen3:30b` | ~19 GB | Agent tasks, fast, thinking mode — best speed/quality ratio |
| `qwen3:32b` | ~20 GB | Agentic coding, reasoning, strong all-rounder |
| `deepseek-r1:32b` | ~20 GB | Pure reasoning, chain-of-thought |
| `deepseek-r1:70b` | ~43 GB | Stronger reasoning, agentic coding (default chat model) |
| `qwen2.5-coder:7b` | ~5 GB | Fast tab completion (low RAM) |
| `qwen2.5-coder:14b` | ~9 GB | Tab completion, lightweight coding (default autocomplete) |
| `qwen2.5-coder:32b` | ~20 GB | Code-focused tasks, no reasoning needed |
| `qwen3:235b` | ~140 GB | Best open model — needs >128 GB RAM |
| `none` | — | Skip Ollama setup; cloud AI tools still installed |

Any model available in your local Ollama instance can be used.

## Using the tools

### Aider
```bash
# Uses the configured chat model via host Ollama
aider src/MyFile.cs
```

### Codex CLI
```bash
# Terminal agent using the host model, through the "local" profile
codex --profile local "add error handling to the login controller"
```

Plain `codex` keeps its normal default (your `codex login`). `~/.codex` is a volume shared by every dever-labs container, so the host model is a profile and not Codex's default: containers without a host model server would otherwise be pointed at it too.

### Continue.dev
Open the Continue panel in VS Code. The chat model is used for inline chat; the autocomplete model handles tab completion separately for lower latency.

## Configuration

`ai-connect` writes the tool configs at container start and rewrites its own on every start. A config you edited is left alone once you remove the `written by ai-connect` line at the top. To reset a config, delete the file and restart the container:

| Tool | Config file |
|------|-------------|
| Aider | `~/.aider.conf.yml` |
| Codex CLI | `~/.codex/local.config.toml` |
| Continue.dev | `~/.continue/config.json` |

To use a different model, edit the relevant config file. Any model available in your Ollama instance can be used — run `ollama list` on the host to see what's installed.

## Using a custom Ollama endpoint

Set `OLLAMA_HOST` in your devcontainer's `remoteEnv` to override the auto-detected endpoint:

```jsonc
"remoteEnv": {
  "OLLAMA_HOST": "http://my-ollama-server:11434"
}
```

This is useful when running a shared Ollama instance on a remote machine or in Kubernetes.

## Troubleshooting

### MLX server fails to start (Apple Silicon)

**`mlx_lm.server is not available`**

The `mlx` C extension is not installed or is broken. Fix with:
```bash
pip3 install --upgrade mlx mlx-lm
```
Then re-run `mlx-setup`.

**`MLX server did not start within 60 seconds`**

Loading a large model (e.g. `deepseek-r1:70b`) for the first time can take several minutes. The server process is still running in the background. Wait a moment and verify:
```bash
curl -s http://localhost:8080/v1/models
```
If that returns models, the server is ready — re-open or rebuild the devcontainer and `ai-connect` will detect it.

**Process exits immediately / no log file**

Run the server in the foreground to see the raw error:
```bash
python3 -m mlx_lm.server \
  --model mlx-community/DeepSeek-R1-Distill-Llama-70B-4bit \
  --port 8080 --host 0.0.0.0
```

### No AI backend detected inside the container

Run `ai-connect` manually to re-detect and rewrite tool configs:
```bash
ai-connect
```
Make sure the host server is reachable at `host.docker.internal:8080` (MLX) or `host.docker.internal:11434` (Ollama) before running this.

## Upgrading to 1.3.0

Earlier versions made the host model Codex's default by writing it into `~/.codex/config.toml`. That directory is now a volume shared by every dever-labs container, so 1.3.0 writes a `local` profile instead and removes the `config.toml` it generated:

- Use `codex --profile local` for the host model. Plain `codex` uses your `codex login` again.
- Rebuild every container that has `local-ai`. A container still on an older version puts the old `config.toml` back each time it starts.

Aider is pinned (currently 0.86.2) and needs Python 3.10-3.12 in `/usr/bin`, which Ubuntu 24.04 has. On a base image without one the build fails with a message saying so.

## Testing

`tests/local-ai/run.sh` (from the repository root; needs Docker and the `devcontainer` CLI) builds the feature on top of the published `python-dev` image and checks the Aider install and what `ai-connect` writes, with and without a (fake) host model server. CI runs it on every pull request that touches the feature.
