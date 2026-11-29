#!/usr/bin/env bash
set -euo pipefail

# Create the mount points for the shared credential volumes, owned by vscode.
# Runs once at image build time (not at container start).
#
# Docker seeds a named volume from the image directory on first use, so ownership
# set here is carried into a fresh volume. Without it Docker creates the mount point
# root-owned and the CLIs fail to write their credentials.
#
# The mount targets in devcontainer-feature.json are fixed to /home/vscode, so the
# directories belong to vscode whatever remoteUser the consuming repo uses.
if ! id vscode >/dev/null 2>&1; then
  echo "credential-volumes: no vscode user in this image; the mounts target /home/vscode" >&2
  exit 1
fi

install -d -o vscode -g vscode \
  /home/vscode/.config \
  /home/vscode/.config/gh \
  /home/vscode/.copilot \
  /home/vscode/.claude
