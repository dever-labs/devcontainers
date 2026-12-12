# copilot-volume

Mounts the shared `dever-labs-copilot` volume at `~/.copilot`, so the GitHub Copilot CLI is logged in once (`copilot /login`) and stays logged in across every dever-labs devcontainer and every rebuild. Only that directory is persisted; the rest of the home directory still comes fresh from the image.

Every dever-labs image already includes this feature. Add it yourself only on a different base image:

```jsonc
"features": {
  "ghcr.io/dever-labs/devcontainers/features/copilot-volume:1": {}
}
```

The mount target is fixed to `/home/vscode` (feature mounts can't follow `remoteUser`), so the image needs a `vscode` user (the build fails without one) and `remoteUser` `vscode`. The mount point is created owned by `vscode` and readable only by it, so a new volume is writable without a `chown`. A volume an older image created root-owned is fixed on its own if it is still empty (Docker re-applies the image's ownership to an empty volume); if one with contents is root-owned, run `sudo chown -R vscode:vscode ~/.copilot` once.

**Trusted repositories only.** The volume is shared by every container that mounts it, so any repo you open with it (its setup scripts, its dependencies, an agent running without permission prompts) can read the login. If you suspect a login leaked, revoke it with the provider and remove the volume ([Resetting credentials](../../../docs/github-auth.md#resetting-credentials)).

The [`agent-personas`](../agent-personas/README.md) feature keeps its review agents in `~/.copilot` as well.
