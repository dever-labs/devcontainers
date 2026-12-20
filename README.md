# dever-labs devcontainers

Shared, pre-built devcontainer images for the dever-labs organisation — ready for **human developers** and **AI coding agents** (GitHub Copilot, Claude Code, Codex).

All service repos reference an image from here. No per-repo builds, no drift between environments.

## Available images

| Image | Pull | Toolchain | Extras |
|-------|------|-----------|--------|
| [`dotnet-dev`](docs/dotnet-dev.md) | `docker pull ghcr.io/dever-labs/devcontainers/dotnet-dev:latest` | .NET 10 SDK | Docker-outside-of-Docker, kubectl, Helm, k3d |
| [`frontend-dev`](docs/frontend-dev.md) | `docker pull ghcr.io/dever-labs/devcontainers/frontend-dev:latest` | Node.js 26 | Docker-outside-of-Docker, kubectl, Helm, k3d |
| [`python-dev`](docs/python-dev.md) | `docker pull ghcr.io/dever-labs/devcontainers/python-dev:latest` | Python 3.14 | Docker-outside-of-Docker, kubectl, Helm, k3d |
| [`go-dev`](docs/go-dev.md) | `docker pull ghcr.io/dever-labs/devcontainers/go-dev:latest` | Go 1.26 | Docker-outside-of-Docker, kubectl, Helm, k3d |
| [`rust-dev`](docs/rust-dev.md) | `docker pull ghcr.io/dever-labs/devcontainers/rust-dev:latest` | Rust (stable) + cargo/clippy/rustfmt | Docker-outside-of-Docker, kubectl, Helm, k3d |
| [`flutter-dev`](docs/flutter-dev.md) | `docker pull ghcr.io/dever-labs/devcontainers/flutter-dev:latest` | Flutter stable + Dart SDK | Web, Linux, Android targets (iOS requires macOS runner) |
| [`infra-dev`](docs/infra-dev.md) | `docker pull ghcr.io/dever-labs/devcontainers/infra-dev:latest` | Terraform, Azure CLI, AWS CLI, gcloud, Hetzner `hcloud`, ArgoCD, Flux | Docker-outside-of-Docker, kubectl, Helm, k3d |
| [`node-dev`](docs/node-dev.md) | `docker pull ghcr.io/dever-labs/devcontainers/node-dev:latest` | Node.js 26 | Docker-outside-of-Docker, kubectl, Helm, k3d |

All images include: **git**, **GitHub CLI**, **GitHub Copilot CLI**, **Claude Code**, and **Codex CLI** (AI CLI versions are pinned), plus the [`agent-personas`](features/src/agent-personas/README.md) feature — shared read-only review agents (**architect**, **devops**, **docs**, **security**, **qa**, **po**, **pm**) available in GitHub Copilot (Chat + CLI), Claude Code, and Codex, so every dever-labs devcontainer reviews changes with the same set of lenses whichever agent you use. Select one from the agent picker in VS Code, or run `copilot --agent <name>` / `claude --agent <name>` from the terminal, or ask Codex to use the agent by name. Repositories add their own instructions, skills and persona overlays on top — run `agent-personas init` and see [docs/agent-setup.md](docs/agent-setup.md). Every image also includes [`devx`](https://github.com/dever-labs/devx) — a declarative local dev task orchestrator (`devx up`/`status`/`logs`/`doctor`, ...).

## Available features

Features are opt-in add-ons that layer on top of any base image. Add them to your project's `.devcontainer/devcontainer.json`.

| Feature | Reference | What it adds |
|---------|-----------|--------------|
| [`local-ai`](features/src/local-ai/README.md) | `ghcr.io/dever-labs/devcontainers/features/local-ai:1` | Optional local model setup for Aider, Codex and Continue.dev |
| [`gh-volume`](features/src/gh-volume/README.md), [`copilot-volume`](features/src/copilot-volume/README.md), [`claude-volume`](features/src/claude-volume/README.md) | `ghcr.io/dever-labs/devcontainers/features/<name>:1` | One shared login volume per CLI (gh, Copilot CLI, Claude Code). Already in every image; add the ones you need only to repos that use a different base image. |
| [`agent-personas`](features/src/agent-personas/README.md) | `ghcr.io/dever-labs/devcontainers/features/agent-personas:1` | Shared read-only review agents. Already in every image; add it only to repos that use a different base image. |
| [`devx`](https://github.com/dever-labs/devx/blob/main/docs/install.md) | `ghcr.io/dever-labs/devx/cli:1` | Installs the `devx` developer orchestration CLI (`devx ai`, `devx dev`, `devx doctor`, ...). Published from [dever-labs/devx](https://github.com/dever-labs/devx), not this repo. Already in every image. Option `version` selects the release tag. |
| [`openbao-secrets`](features/src/openbao-secrets/README.md) | `ghcr.io/dever-labs/devcontainers/features/openbao-secrets:2` | Optional, generic: OpenBao CLI + `secrets-gh-login` to fetch a GitHub token from a server you configure via env vars, signing in with OpenBao's OIDC login in the browser. Not in any image; no built-in server. |

## Using an image in a service repo

Add a `.devcontainer/devcontainer.json` that references the pre-built image. The devcontainer spec doesn't support inheritance, so a small set of runtime properties (mounts, env, extensions) must be repeated in each repo. Copy the template below and add your repo-specific extensions at the bottom.

```jsonc
{
  "name": "my-service",
  // Replace with the image that matches your stack.
  // Available: dotnet-dev, frontend-dev, node-dev, python-dev, go-dev, rust-dev, flutter-dev, infra-dev
  "image": "ghcr.io/dever-labs/devcontainers/<name>:latest",

  // Images with k3d (all except flutter-dev) include
  // k3d-cluster-init. Add this to auto-start a local cluster on each container start.
  // "postStartCommand": "k3d-cluster-init",

  "customizations": {
    "vscode": {
      "extensions": [
        // Add your stack-specific extensions below
      ]
    }
  }
}
```

No build step in the service repo. When the shared image updates, every repo picks it up on the next container rebuild.

Every image includes the Codex, Claude Code and GitHub Copilot VS Code extensions and terminal commands. Run `codex --version`, `claude --version` and `copilot --version` to check the installation. Sign in with `codex login`, `claude` and `copilot /login`. All three work without `local-ai` or a host model server. All three keep their login in a shared volume (below), so you sign in once.

## Optional local AI setup

For local models, add the [`local-ai` feature](features/src/local-ai/README.md) to your devcontainer configuration.

```jsonc
"features": {
  "ghcr.io/dever-labs/devcontainers/features/local-ai:1": {}
}
```

The `local-ai` feature connects to Ollama running on your host machine. Run the setup script once to install Ollama, pull the default models, and verify everything works:

```bash
bash scripts/ollama-setup
```

This installs Ollama if missing, starts it, pulls `deepseek-r1:70b`, and confirms the API is reachable from devcontainers.

Other host scripts (run from a clone, or via `dever <script>`, which downloads the script from `main` and runs it, so review the script before running it):

| Script | Purpose |
|--------|---------|
| `scripts/ai-setup` | Detects the platform: runs `mlx-setup` on Apple Silicon, `ollama-setup` elsewhere |
| `scripts/mlx-setup [model]` | MLX-LM inference server for Apple Silicon |
| `scripts/dever <script>` | Convenience wrapper that fetches and runs a script from this repo |

## Using with AI agents

These images are designed to work as autonomous agent environments, not just IDE containers.

### GitHub Copilot Coding Agent / Copilot Workspace

The images are compatible with [GitHub Copilot coding agent](https://docs.github.com/en/copilot/concepts/agents/coding-agent/about-coding-agent). Reference the image in your repo's `.devcontainer/devcontainer.json` and Copilot will use it automatically.

### Claude Code

Claude Code is pre-installed as a VS Code extension (`anthropics.claude-code`) and as the `claude` CLI; the GitHub Copilot CLI (`copilot`) and the Codex CLI (`codex`) are installed too. For headless agent use:

```bash
docker run --rm -it ghcr.io/dever-labs/devcontainers/dotnet-dev:latest bash
```

### Authentication

All images mount a shared Docker volume — `dever-labs-gh-config` — to `~/.config/gh`. Authenticate once inside any container and every dever-labs devcontainer picks it up automatically, across rebuilds and repos.

```bash
# Run once, inside any container
gh auth login
```

Docker volumes are OS-agnostic — this works on macOS, Linux, and Windows without any host path configuration.

Images no longer forward `GITHUB_TOKEN` from your host: an expired host token used to override the working credentials. See [docs/github-auth.md](docs/github-auth.md). Automated environments (Copilot coding agent) still provide `GITHUB_TOKEN` themselves, and `gh` honours it.

The AI CLIs persist the same way, each through its own shared volume — log in once in any container:

| Volume | Mount | Log in with |
|--------|-------|-------------|
| `dever-labs-copilot` | `~/.copilot` | `copilot /login` |
| `dever-labs-claude` | `~/.claude` | `claude` (follow the prompts) |
| `dever-labs-codex` | `~/.codex` | `codex login` |

Each volume comes from its own feature ([`gh-volume`](features/src/gh-volume/README.md), [`copilot-volume`](features/src/copilot-volume/README.md), [`claude-volume`](features/src/claude-volume/README.md), [`codex-volume`](features/src/codex-volume/README.md)), and only that tool's directory is persisted; the rest of the home directory still comes fresh from the image. Each feature creates its mount point owned by `vscode`, so a newly created volume is writable without a `chown` workaround. A volume an older image created root-owned is fixed on its own while still empty; one that already has contents needs `sudo chown -R vscode:vscode <dir>` once. `claude-volume` also sets `CLAUDE_CONFIG_DIR=/home/vscode/.claude`, as [Anthropic recommends](https://code.claude.com/docs/en/devcontainer#persist-authentication-and-settings-across-rebuilds), so Claude Code keeps all of its state, including `.claude.json`, in the volume.

> **Only open trusted repositories with these images.** The login volumes are shared by every container, so any repo opened with a dever-labs image (its setup scripts, dependencies, or an agent) can read your gh, Copilot, Claude and Codex logins.

→ [Full authentication guide](docs/github-auth.md)

## How CI builds images

```
images/dotnet-dev/devcontainer.json
         │
         ▼  (push to main → GitHub Actions)
ghcr.io/dever-labs/devcontainers/dotnet-dev:latest   [public]
         │
         ▼  (service repos reference)
.devcontainer/devcontainer.json → "image": "ghcr.io/..."
```

On push to `main`, only images affected by the change are rebuilt (changes to `images/Dockerfile`, `images/scripts/`, or `features/` rebuild all). All images are also rebuilt weekly to pick up base-image security updates. A `workflow_dispatch` input lets you rebuild a single named image.

Pull requests build each affected image (native AMD64 and ARM64, no push) against the in-repo features and run `.github/scripts/smoke-test.sh` to check that the AI CLIs start, the expected tools are on `PATH` and the credential mount points are owned by `vscode`. Changes to the `openbao-secrets` feature also run `tests/openbao-secrets/run.sh`, an end-to-end sign-in against a throwaway Keycloak and OpenBao, and changes to `local-ai` run `tests/local-ai/run.sh`, which builds the feature on `python-dev` and checks what it installs and configures.

### Image tags

| Tag | Meaning |
|-----|---------|
| `latest` | Most recent build of `main` — moves on every rebuild |
| `<yyyymmdd>-<sha>` | Immutable tag for a specific build (build date + commit) — pin to this for reproducibility or rollback |
| `vX.Y.Z`, `vX.Y`, `vX` | Created when a `v*` git tag is pushed |

Tool versions are pinned via `ARG`s in the Dockerfiles and feature `version` options in `images/*/devcontainer.json`. [Renovate](renovate.json) opens a weekly PR for each annotated pin (`# renovate:` / `// renovate:` comments); the PR build and smoke tests validate it. Dependabot handles GitHub Actions and base images. The Node major (`NODE_MAJOR`) is bumped manually, LTS only.

## One-time setup: make packages public

Package visibility on GHCR persists across pushes — set each image to public once and it stays public forever regardless of how many times CI rebuilds it.

For each image, go to **github.com/orgs/dever-labs/packages**, open the package, and under **Package settings → Change visibility → Public**.

Do this once per image after its first CI build, and once per feature package (`ghcr.io/dever-labs/devcontainers/features/<name>`) after it is first published — including `gh-volume`, `copilot-volume` and `claude-volume`. Until then, repos outside the org can't pull them.

## Adding a new image

1. Create `images/<name>/devcontainer.json` using an existing image as a template; point `build.dockerfile` at `../Dockerfile` (shared) unless the image needs its own.
2. Add the image to `.github/scripts/smoke-test.sh`.
3. Push to `main` — CI builds and pushes `ghcr.io/dever-labs/devcontainers/<name>:latest`.
4. Reference it in service repos.

## Modifying an existing image

Edit `images/<name>/devcontainer.json` (or the shared `images/Dockerfile`) via a pull request; CI builds and smoke-tests it before merge. Service repos pick up the change on their next container rebuild — no changes needed in service repos.

## Conventions

- Base image: `mcr.microsoft.com/devcontainers/base:ubuntu-24.04`
- Feature versions: pin to `major.minor` (e.g. `"version": "10.0"`) so patch updates flow automatically.
- Keep images generic for their persona — no project-specific tooling here.

## Repository scope

The images under `images/` are the core product. `features/src/local-ai` and the host scripts in `scripts/` (`ollama-setup`, `mlx-setup`, `ai-setup`, `dever`) are optional org tooling that happen to live here; they are not part of any base image and should be split into their own repository if they grow. `devx` itself lives in [dever-labs/devx](https://github.com/dever-labs/devx) — only its feature *reference* is consumed here.

