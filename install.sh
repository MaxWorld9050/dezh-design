#!/usr/bin/env bash
# dezh subscription design installer for PasarGuard
# Usage: bash <(curl -Ls https://raw.githubusercontent.com/USER/REPO/main/install.sh)
set -euo pipefail

# --- set these to your GitHub repo ---
GITHUB_USER="MaxWorld9050"
GITHUB_REPO="dezh-design"
GITHUB_BRANCH="main"
# -------------------------------------

RAW="https://raw.githubusercontent.com/${GITHUB_USER}/${GITHUB_REPO}/${GITHUB_BRANCH}"
DEST_DIR="/var/lib/pasarguard/templates/subscription"
ENV_FILE="/opt/pasarguard/.env"

echo "==> dezh design installer"

if [ "$(id -u)" -ne 0 ]; then
  echo "Please run as root." >&2
  exit 1
fi

if [ ! -f "$ENV_FILE" ]; then
  echo "PasarGuard not found at /opt/pasarguard — install the panel first." >&2
  exit 1
fi

echo "==> Downloading design..."
mkdir -p "$DEST_DIR"
curl -fsSL "${RAW}/index.html" -o "${DEST_DIR}/index.html"
echo "    Saved to ${DEST_DIR}/index.html ($(du -h "${DEST_DIR}/index.html" | cut -f1))"

echo "==> Configuring PasarGuard..."
grep -qxF 'CUSTOM_TEMPLATES_DIRECTORY="/var/lib/pasarguard/templates/"' "$ENV_FILE" \
  || echo 'CUSTOM_TEMPLATES_DIRECTORY="/var/lib/pasarguard/templates/"' >> "$ENV_FILE"
grep -qxF 'SUBSCRIPTION_PAGE_TEMPLATE="subscription/index.html"' "$ENV_FILE" \
  || echo 'SUBSCRIPTION_PAGE_TEMPLATE="subscription/index.html"' >> "$ENV_FILE"

echo "==> Restarting PasarGuard..."
cd /opt/pasarguard
docker compose up -d --force-recreate

echo ""
echo "Done. Open a subscription link in your browser to see the dezh design."
