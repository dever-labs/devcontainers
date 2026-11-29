#!/usr/bin/env bash
set -euo pipefail

# Create the mount points for the shared credential volumes and install the start-up script.
# Runs once at image build time (not at container start).
#
# Docker seeds a named volume from the image directory on first use, so ownership
# set here is carried into a fresh volume. Without it Docker creates the mount point
# root-owned and the CLIs fail to write their credentials.
#
# The mount targets in devcontainer-feature.json are fixed to /home/vscode (feature mounts
# can't depend on the remote user). The directories belong to vscode when the image has
# that user, so the shared volumes stay usable by every dever-labs image; otherwise they
# belong to the remote user. credential-volumes-start links another user's home to them.

FEATURE_DIR="$(dirname "$0")"
SHARE_DIR=/usr/local/share/credential-volumes

# Single list of mount points relative to /home/vscode (must match "mounts" in
# devcontainer-feature.json), read by credential-volumes-start and the image smoke test.
mkdir -p "$SHARE_DIR"
cat > "$SHARE_DIR/mount-points" <<'LIST'
.config/gh
.copilot
.claude
LIST

cp "${FEATURE_DIR}/credential-volumes-start" /usr/local/bin/credential-volumes-start
chmod +x /usr/local/bin/credential-volumes-start

OWNER=vscode
id "$OWNER" >/dev/null 2>&1 || OWNER="${_REMOTE_USER:-root}"

install -d -o "$OWNER" -g "$(id -gn "$OWNER")" /home/vscode /home/vscode/.config
while read -r rel; do
  install -d -o "$OWNER" -g "$(id -gn "$OWNER")" "/home/vscode/$rel"
done < "$SHARE_DIR/mount-points"
