#!/usr/bin/env bash
set -euo pipefail

# Create the mount point for the dever-labs-copilot volume, owned by vscode.
# Runs once at image build time (not at container start).
#
# Docker seeds a named volume from the image directory on first use, so ownership set
# here is carried into a fresh volume. Without it Docker creates the mount point
# root-owned and GitHub Copilot CLI can't write its login. The mount target is fixed to
# /home/vscode (feature mounts can't follow remoteUser).

DIR=/home/vscode/.copilot

# Without a vscode user nothing could write to the volume (and claude-volume would point
# CLAUDE_CONFIG_DIR at an unwritable directory), so fail the build instead of half-working.
if ! id vscode >/dev/null 2>&1; then
  echo "copilot-volume: this image has no vscode user; the volume mounts at $DIR and needs remoteUser vscode" >&2
  exit 1
fi
parent=$(dirname "$DIR")
[ "$parent" = /home/vscode ] || install -d -o vscode -g vscode "$parent"
# 0700: the directory holds a login token, so only vscode may read it
install -d -m 0700 -o vscode -g vscode "$DIR"
