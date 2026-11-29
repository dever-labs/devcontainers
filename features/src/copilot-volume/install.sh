#!/usr/bin/env bash
set -euo pipefail

# Create the mount point for the dever-labs-copilot volume, owned by vscode, and install the
# start-up ownership repair. Runs once at image build time (not at container start).
#
# Docker seeds a named volume from the image directory on first use, so ownership set
# here is carried into a fresh volume. Without it Docker creates the mount point
# root-owned and GitHub Copilot CLI can't write its login. The mount target is fixed to
# /home/vscode (feature mounts can't follow remoteUser).

DIR=/home/vscode/.copilot

install -m 0755 "$(dirname "$0")/fix-volume-owner" /usr/local/bin/fix-volume-owner

# Registry of dever-labs volume mount points, read by the image smoke test
mkdir -p /usr/local/share/dever-labs-volumes
echo "$DIR" > /usr/local/share/dever-labs-volumes/copilot-volume

if ! id vscode >/dev/null 2>&1; then
  echo "copilot-volume: no vscode user in this image; the volume mounts at $DIR, skipping mount-point setup" >&2
  exit 0
fi
parent=$(dirname "$DIR")
[ "$parent" = /home/vscode ] || install -d -o vscode -g vscode "$parent"
install -d -o vscode -g vscode "$DIR"
