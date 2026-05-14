#!/usr/bin/env bash
# Rebuild the standalone Extraction Studio UI. Required when port 3002 serves MedicatiePoort / Health instead.
# Needs GitHub access to harmbruinsapi/synergytechhub_extraction_studio (SSH agent or HTTPS credentials).
set -euo pipefail
cd "$(dirname "$0")/../.."

echo "Verify current image (should NOT show MedicatiePoort in <title>):"
curl -fsS -H 'Accept-Encoding: identity' "http://127.0.0.1:3002/" | head -20 || true

if [[ "${SSH_AUTH_SOCK:-}" ]]; then
  export DOCKER_BUILDKIT=1
  docker compose build --ssh default --no-cache extraction-studio-frontend
else
  echo "SSH_AUTH_SOCK not set. Start ssh-agent, ssh-add, then re-run, or clone the repo and set build context manually."
  exit 1
fi

docker compose up -d extraction-studio-frontend

echo "After rebuild:"
curl -fsS -H 'Accept-Encoding: identity' "http://127.0.0.1:3002/" | head -25
