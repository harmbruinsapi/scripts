#!/usr/bin/env bash
# Deploy the main-backend Docker image to the Synergy platform stack and Roelf customer stack.
#
# From a machine with SSH + Docker (your laptop or bastion):
#   export DEPLOY_HOST=your.server.ip
#   export DEPLOY_USER=ubuntu
#   export SSH_KEY=~/.ssh/id_rsa_synergytechhub   # optional; defaults to ssh(1) defaults
#
# Optional: space-separated directories on the REMOTE host that contain docker-compose.yml
# with a `backend` service using image project-backend:latest (or equivalent).
# Defaults: main Project + Roelf (roelfbruins) + optional synergy-named customer dir.
#   export REMOTE_COMPOSE_DIRS="/opt/synergytechhub/Project /opt/synergy-customers/roelfbruins /opt/synergy-customers/synergy"
#
#   ./Scripts/deployment/deploy-roelf-synergy-backend.sh
#
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
DEPLOY_HOST="${DEPLOY_HOST:-}"
DEPLOY_USER="${DEPLOY_USER:-ubuntu}"
SSH_KEY="${SSH_KEY:-}"
REMOTE_COMPOSE_DIRS="${REMOTE_COMPOSE_DIRS:-/opt/synergytechhub/Project /opt/synergy-customers/roelfbruins /opt/synergy-customers/synergy}"
IMAGE_NAME="${IMAGE_NAME:-project-backend:latest}"
IMAGE_TAR_GZ="${IMAGE_TAR_GZ:-/tmp/project-backend-deploy-$$.tar.gz}"
BACKEND_DIR="$REPO_ROOT/main-backend"
# Compose service name for the Spring API (most stacks use `backend`).
BACKEND_SERVICE="${BACKEND_SERVICE:-backend}"

ssh_base() {
  if [[ -n "$SSH_KEY" ]]; then
    ssh -i "$SSH_KEY" -o StrictHostKeyChecking=accept-new "$@"
  else
    ssh -o StrictHostKeyChecking=accept-new "$@"
  fi
}

scp_base() {
  if [[ -n "$SSH_KEY" ]]; then
    scp -i "$SSH_KEY" -o StrictHostKeyChecking=accept-new "$@"
  else
    scp -o StrictHostKeyChecking=accept-new "$@"
  fi
}

if [[ -z "$DEPLOY_HOST" ]]; then
  echo "Error: set DEPLOY_HOST to the server hostname or IP." >&2
  echo "Example: DEPLOY_HOST=51.210.127.169 $0" >&2
  exit 1
fi

echo "==> Building backend JAR and checksum in $BACKEND_DIR"
(cd "$BACKEND_DIR" && mvn -q package -DskipTests)
JAR="$(find "$BACKEND_DIR/target" -maxdepth 1 -type f -name 'spring-ai-pipeline-*.jar' \
  ! -name '*sources.jar' ! -name '*javadoc.jar' | head -n 1)"
if [[ -z "$JAR" || ! -f "$JAR" ]]; then
  echo "Error: no spring-ai-pipeline JAR in $BACKEND_DIR/target" >&2
  exit 1
fi
sha256sum "$JAR" | awk '{print $1}' > "${JAR}.sha256"
echo "    JAR: $JAR"

echo "==> Building Docker image $IMAGE_NAME (repo root compose)"
(cd "$REPO_ROOT" && docker compose build backend)

echo "==> Saving image to $IMAGE_TAR_GZ"
docker save "$IMAGE_NAME" | gzip > "$IMAGE_TAR_GZ"

REMOTE_TAR="/tmp/$(basename "$IMAGE_TAR_GZ")"
echo "==> Copying image to $DEPLOY_USER@$DEPLOY_HOST:$REMOTE_TAR"
scp_base "$IMAGE_TAR_GZ" "$DEPLOY_USER@$DEPLOY_HOST:$REMOTE_TAR"
rm -f "$IMAGE_TAR_GZ"

echo "==> Loading image on remote and restarting backend in each stack"
REMOTE_SCRIPT=$(cat <<EOF
set -euo pipefail
gzip -dc "$REMOTE_TAR" | docker load
rm -f "$REMOTE_TAR"
for dir in $REMOTE_COMPOSE_DIRS; do
  if [[ ! -d "\$dir" ]]; then
    echo "    (skip missing dir) \$dir"
    continue
  fi
  if [[ ! -f "\$dir/docker-compose.yml" && ! -f "\$dir/docker-compose.yaml" ]]; then
    echo "    (skip no compose) \$dir"
    continue
  fi
  echo "    --> \$dir"
  cd "\$dir"
  if docker compose config --services 2>/dev/null | grep -qx "$BACKEND_SERVICE"; then
    docker compose up -d --force-recreate "$BACKEND_SERVICE"
  else
    echo "       no '$BACKEND_SERVICE' service in \$dir/docker-compose.yml — set BACKEND_SERVICE or add compose file"
  fi
done
echo "Remote deploy steps finished."
docker ps --format 'table {{.Names}}\t{{.Status}}' | grep -E 'backend|NAMES' || true
EOF
)

ssh_base "$DEPLOY_USER@$DEPLOY_HOST" bash -s <<< "$REMOTE_SCRIPT"

echo "==> Done. Verify: curl -fsS http://<host>:<port>/api/v1/health on each stack."
