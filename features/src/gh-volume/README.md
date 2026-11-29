# gh-volume

Mounts the shared `dever-labs-gh-config` volume at `~/.config/gh`, so the GitHub CLI is logged in once (`gh auth login`) and stays logged in across every dever-labs devcontainer and every rebuild. Only that directory is persisted; the rest of the home directory still comes fresh from the image.

Every dever-labs image already includes this feature. Add it yourself only on a different base image:

```jsonc
"features": {
  "ghcr.io/dever-labs/devcontainers/features/gh-volume:1": {}
}
```

The mount target is fixed to `/home/vscode` (feature mounts can't follow `remoteUser`), so use it on images whose `remoteUser` is `vscode`. The mount point is created owned by `vscode`, so a new volume is writable without a `chown`; a volume an older image created root-owned is handed back to `vscode` at container start (`fix-volume-owner`, using passwordless `sudo`).

**Trusted repositories only.** The volume is shared by every container that mounts it, so any repo you open with it (its setup scripts, its dependencies, an agent running without permission prompts) can read the login. If you suspect a login leaked, revoke it with the provider and remove the volume ([Resetting credentials](../../../docs/github-auth.md#resetting-credentials)).

In GitHub Codespaces, `gh` uses the `GITHUB_TOKEN` the codespace provides, so no login is needed.
