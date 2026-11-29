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

FEATURE_DIR="$(dirname "$0")"
SHARE_DIR=/usr/local/share/credential-volumes

# Single list of mount points (must match "mounts" in devcontainer-feature.json), read by
# credential-volumes-fix-owner at container start and by the image smoke test.
mkdir -p "$SHARE_DIR"
cat > "$SHARE_DIR/mount-points" <<'LIST'
/home/vscode/.config/gh
/home/vscode/.copilot
/home/vscode/.claude
LIST

cp "${FEATURE_DIR}/credential-volumes-fix-owner" /usr/local/bin/credential-volumes-fix-owner
chmod +x /usr/local/bin/credential-volumes-fix-owner

if ! id vscode >/dev/null 2>&1; then
  echo "credential-volumes: no vscode user in this image; the volumes mount under /home/vscode, skipping mount-point setup" >&2
  exit 0
fi

install -d -o vscode -g vscode /home/vscode/.config
while read -r dir; do
  install -d -o vscode -g vscode "$dir"
done < "$SHARE_DIR/mount-points"
