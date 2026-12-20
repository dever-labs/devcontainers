#!/usr/bin/env bash
set -euo pipefail

# Install AI coding tools inside the devcontainer image.
# Runs once at image build time (not at container start).

apt-get update
apt-get install -y --no-install-recommends python3-pip python3-venv

# aider-chat — isolated venv avoids conflicts with system packages
# setuptools and wheel must be listed explicitly on Python 3.12+ where venvs ship without them
# renovate: datasource=pypi depName=aider-chat
AIDER_VERSION=0.86.2
# This Aider release needs Python 3.10-3.12 (update the range when the pin moves). Use a
# system Python, not whatever python3 is first on PATH: python-dev puts a newer one first,
# and python3-venv above belongs to the system Python.
AIDER_PYTHON=""
for py in /usr/bin/python3 /usr/bin/python3.12 /usr/bin/python3.11 /usr/bin/python3.10; do
  if [ -x "$py" ] && "$py" -c 'import sys; sys.exit(not ((3, 10) <= sys.version_info[:2] < (3, 13)))'; then
    AIDER_PYTHON="$py"
    break
  fi
done
if [ -z "$AIDER_PYTHON" ]; then
  echo "local-ai: Aider ${AIDER_VERSION} needs Python 3.10-3.12, and this image has none in /usr/bin" >&2
  exit 1
fi
"$AIDER_PYTHON" -m venv /opt/aider
/opt/aider/bin/pip install --upgrade pip setuptools wheel "aider-chat==${AIDER_VERSION}"
ln -sf /opt/aider/bin/aider /usr/local/bin/aider

# Keep the versions baked into dever-labs images. Fill in missing CLIs on other images.
packages=()
command -v codex >/dev/null 2>&1 || packages+=(@openai/codex)
command -v copilot >/dev/null 2>&1 || packages+=(@github/copilot)
command -v claude >/dev/null 2>&1 || packages+=(@anthropic-ai/claude-code)
if (( ${#packages[@]} )); then
  npm install -g "${packages[@]}"
fi

# Persist the chosen model so ai-connect can read it at container start
mkdir -p /etc/local-ai
echo "${MODEL:-deepseek-r1:70b}" > /etc/local-ai/model
echo "${AUTOCOMPLETE_MODEL:-qwen2.5-coder:14b}" > /etc/local-ai/autocomplete-model

# ai-connect — detects host AI backend and writes tool configs at container start
cp "$(dirname "$0")/ai-connect" /usr/local/bin/ai-connect
chmod +x /usr/local/bin/ai-connect

# dever — convenience command to run scripts from dever-labs/devcontainers
curl -fsSL "https://raw.githubusercontent.com/dever-labs/devcontainers/main/scripts/dever" \
  -o /usr/local/bin/dever
chmod +x /usr/local/bin/dever

# Pre-create credential directories owned by the container user.
# When a named volume is mounted over a directory, Docker seeds the volume
# from the image on first use — so ownership set here is preserved in the volume.
# Without this, Docker creates the mount point as root and tools fail to write.
TARGET_HOME="${_REMOTE_USER_HOME:-/home/vscode}"
TARGET_USER="${_REMOTE_USER:-vscode}"
mkdir -p \
  "${TARGET_HOME}/.codex" \
  "${TARGET_HOME}/.claude" \
  "${TARGET_HOME}/.copilot" \
  "${TARGET_HOME}/.continue" \
  "${TARGET_HOME}/.config/gh"
chown -R "${TARGET_USER}:${TARGET_USER}" \
  "${TARGET_HOME}/.codex" \
  "${TARGET_HOME}/.claude" \
  "${TARGET_HOME}/.copilot" \
  "${TARGET_HOME}/.continue" \
  "${TARGET_HOME}/.config/gh"

apt-get clean
rm -rf /var/lib/apt/lists/*
