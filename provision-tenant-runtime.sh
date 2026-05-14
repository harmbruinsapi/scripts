#!/usr/bin/env bash
set -euo pipefail

# Provisions tenant runtime containers using ports from Stack Control metadata.
# It also clones required AI/OVH env vars from a known-good backend container.
#
# Usage:
#   Scripts/provision-tenant-runtime.sh <tenant>
# Optional env:
#   STACK_CONTROL_API (default: http://127.0.0.1:3500/api/stack-control)
#   BASE_BACKEND_CONTAINER (default: synergy-backend)
#   DOCKER_NETWORK (auto-detected from stack-control-frontend if not set)

TENANT="${1:-}"
if [[ -z "$TENANT" ]]; then
  echo "Usage: $0 <tenant>"
  exit 1
fi

STACK_CONTROL_API="${STACK_CONTROL_API:-http://127.0.0.1:3500/api/stack-control}"
BASE_BACKEND_CONTAINER="${BASE_BACKEND_CONTAINER:-synergy-backend}"
IDENTITY_NETWORK_NAME="${IDENTITY_NETWORK_NAME:-identity-shared}"

if [[ -z "${DOCKER_NETWORK:-}" ]]; then
  DOCKER_NETWORK="$(docker inspect stack-control-frontend --format '{{range $k, $v := .NetworkSettings.Networks}}{{$k}}{{end}}' 2>/dev/null || true)"
fi
if [[ -z "${DOCKER_NETWORK:-}" ]]; then
  DOCKER_NETWORK="synergytechhub-vscode_synergy-network"
fi

echo "[info] tenant=$TENANT"
echo "[info] api=$STACK_CONTROL_API"
echo "[info] base_backend=$BASE_BACKEND_CONTAINER"
echo "[info] docker_network=$DOCKER_NETWORK"
echo "[info] identity_network=$IDENTITY_NETWORK_NAME"

docker network create "$IDENTITY_NETWORK_NAME" >/dev/null 2>&1 || true

if ! docker ps --format '{{.Names}}' | grep -Eq '^(user-management|user-management-service)$'; then
  echo "[error] shared user-management-service container is not running"
  exit 1
fi

if ! docker ps --format '{{.Names}}' | grep -Eq '^(domain-knowledge|domain-knowledge-service|synergy-domain-knowledge)$'; then
  echo "[error] shared domain-knowledge-service container is not running"
  exit 1
fi

STACKS_JSON="$(curl -fsSL "$STACK_CONTROL_API/stacks")"

get_stack_id() {
  local name="$1"
  echo "$STACKS_JSON" | jq -r --arg name "$name" '
    .stacks[]
    | select(.stackName == $name)
    | select((((.variables // []) | map(select(.key == "STACK_CONTROL_ARCHIVED" and ((.value // "") | ascii_downcase) == "true")) | length) == 0))
    | .id
  ' | head -n1
}

get_stack_port() {
  local id="$1"
  local role="$2"
  echo "$STACKS_JSON" | jq -r --arg id "$id" --arg role "$role" '
    .stacks[]
    | select(.id == $id)
    | if $role == "backend" then (.backendConfig.port // empty) else (.frontendConfig.port // empty) end
  ' | head -n1
}

ROOT_ID="$(get_stack_id "$TENANT")"
CARGO_ID="$(get_stack_id "$TENANT-cargo")"
EXTRACTION_ID="$(get_stack_id "$TENANT-extraction-studio")"
HEALTH_ID="$(get_stack_id "$TENANT-health")"

if [[ -z "$ROOT_ID" ]]; then
  echo "[error] could not find active stack: $TENANT"
  exit 1
fi

ROOT_BACKEND_PORT="$(get_stack_port "$ROOT_ID" backend)"
ROOT_FRONTEND_PORT="$(get_stack_port "$ROOT_ID" frontend)"
CARGO_BACKEND_PORT="$(get_stack_port "$CARGO_ID" backend)"
CARGO_FRONTEND_PORT="$(get_stack_port "$CARGO_ID" frontend)"
EXTRACTION_BACKEND_PORT="$(get_stack_port "$EXTRACTION_ID" backend)"
EXTRACTION_FRONTEND_PORT="$(get_stack_port "$EXTRACTION_ID" frontend)"
HEALTH_BACKEND_PORT="$(get_stack_port "$HEALTH_ID" backend)"
HEALTH_FRONTEND_PORT="$(get_stack_port "$HEALTH_ID" frontend)"

ROOT_BACKEND_PORT="${ROOT_BACKEND_PORT:-8085}"
ROOT_FRONTEND_PORT="${ROOT_FRONTEND_PORT:-3009}"
CARGO_BACKEND_PORT="${CARGO_BACKEND_PORT:-8086}"
CARGO_FRONTEND_PORT="${CARGO_FRONTEND_PORT:-3011}"
EXTRACTION_BACKEND_PORT="${EXTRACTION_BACKEND_PORT:-8087}"
EXTRACTION_FRONTEND_PORT="${EXTRACTION_FRONTEND_PORT:-3012}"
HEALTH_BACKEND_PORT="${HEALTH_BACKEND_PORT:-8088}"
HEALTH_FRONTEND_PORT="${HEALTH_FRONTEND_PORT:-3013}"

ENV_FILE="/tmp/${TENANT}-backend-ai.env"
docker inspect "$BASE_BACKEND_CONTAINER" --format '{{range .Config.Env}}{{println .}}{{end}}' \
  | grep -E '^(AI_|OVH_|OLLAMA_|QUESTION_API_|OPENAI_|EMBEDDING_|RAG_)' > "$ENV_FILE"

echo "[info] copied $(wc -l < "$ENV_FILE") AI-related env vars from $BASE_BACKEND_CONTAINER"

containers=(
  "$TENANT-backend"
  "$TENANT-frontend"
  "$TENANT-cargo-backend"
  "$TENANT-cargo-frontend"
  "$TENANT-extraction-studio-backend"
  "$TENANT-extraction-studio-frontend"
  "$TENANT-health-backend"
  "$TENANT-health-frontend"
)

for c in "${containers[@]}"; do
  docker rm -f "$c" >/dev/null 2>&1 || true
done

docker run -d \
  --name "$TENANT-backend" \
  --network "$DOCKER_NETWORK" \
  --network-alias backend \
  --restart unless-stopped \
  --add-host=host.docker.internal:host-gateway \
  --env-file "$ENV_FILE" \
  -p "$ROOT_BACKEND_PORT:8080" \
  -e SPRING_DATASOURCE_URL=jdbc:postgresql://synergy-db:5432/synergydb \
  -e SPRING_DATASOURCE_USERNAME=synergyuser \
  -e SPRING_DATASOURCE_PASSWORD=projectpass \
  -e SPRING_PROFILES_ACTIVE=development \
  -e HIBERNATE_DDL_AUTO=none \
  -e USER_MANAGEMENT_ENABLED=true \
  -e USER_MANAGEMENT_BASE_URL=http://user-management-service:8091 \
  -e DOMAIN_KNOWLEDGE_BASE_URL=http://domain-knowledge:8093 \
  -e JWT_SECRET=mySecretKey123456789012345678901234567890 \
  project-backend:latest >/dev/null

docker run -d \
  --name "$TENANT-frontend" \
  --network "$DOCKER_NETWORK" \
  --restart unless-stopped \
  -p "$ROOT_FRONTEND_PORT:80" \
  project-frontend:latest >/dev/null

docker run -d \
  --name "$TENANT-cargo-backend" \
  --network "$DOCKER_NETWORK" \
  --network-alias cargo-backend \
  --restart unless-stopped \
  --add-host=host.docker.internal:host-gateway \
  --env-file "$ENV_FILE" \
  -p "$CARGO_BACKEND_PORT:8091" \
  -e SPRING_DATASOURCE_URL=jdbc:postgresql://synergy-db:5432/synergydb \
  -e SPRING_DATASOURCE_USERNAME=synergyuser \
  -e SPRING_DATASOURCE_PASSWORD=projectpass \
  -e SPRING_PROFILES_ACTIVE=development \
  -e HIBERNATE_DDL_AUTO=update \
  -e MAIN_BACKEND_URL="http://$TENANT-backend:8080" \
  -e EXTRACTION_STUDIO_URL="http://$TENANT-extraction-studio-backend:8090" \
  -e DOMAIN_KNOWLEDGE_BASE_URL=http://domain-knowledge:8093 \
  -e CARGO_UPLOAD_ROOT=/app/generated/cargo \
  -e JWT_SECRET=mySecretKey123456789012345678901234567890 \
  cargo-backend:latest >/dev/null

docker run -d \
  --name "$TENANT-cargo-frontend" \
  --network "$DOCKER_NETWORK" \
  --restart unless-stopped \
  -p "$CARGO_FRONTEND_PORT:80" \
  cargo-frontend:latest >/dev/null

docker run -d \
  --name "$TENANT-extraction-studio-backend" \
  --network "$DOCKER_NETWORK" \
  --network-alias extraction-studio-backend \
  --restart unless-stopped \
  --add-host=host.docker.internal:host-gateway \
  --env-file "$ENV_FILE" \
  -p "$EXTRACTION_BACKEND_PORT:8090" \
  -e SPRING_DATASOURCE_URL=jdbc:postgresql://synergy-db:5432/synergydb \
  -e SPRING_DATASOURCE_USERNAME=synergyuser \
  -e SPRING_DATASOURCE_PASSWORD=projectpass \
  -e SPRING_PROFILES_ACTIVE=development \
  -e HIBERNATE_DDL_AUTO=update \
  -e MAIN_BACKEND_URL="http://$TENANT-backend:8080" \
  -e EXTRACTION_STUDIO_UPLOAD_ROOT=/app/generated/extraction-studio \
  -e DOMAIN_KNOWLEDGE_BASE_URL=http://domain-knowledge:8093 \
  -e JWT_SECRET=mySecretKey123456789012345678901234567890 \
  extraction-studio-backend:latest >/dev/null

docker run -d \
  --name "$TENANT-extraction-studio-frontend" \
  --network "$DOCKER_NETWORK" \
  --restart unless-stopped \
  -p "$EXTRACTION_FRONTEND_PORT:80" \
  extraction-studio-frontend:latest >/dev/null

docker run -d \
  --name "$TENANT-health-backend" \
  --network "$DOCKER_NETWORK" \
  --network-alias health-backend \
  --restart unless-stopped \
  --add-host=host.docker.internal:host-gateway \
  --env-file "$ENV_FILE" \
  -p "$HEALTH_BACKEND_PORT:8092" \
  -e SPRING_DATASOURCE_URL=jdbc:postgresql://host.docker.internal:5434/healthtool \
  -e SPRING_DATASOURCE_USERNAME=healthtool \
  -e SPRING_DATASOURCE_PASSWORD=healthtool_secret \
  -e HEALTH_TOOL_STORAGE_PATH=/app/generated/health/cases.json \
  -e CORS_ALLOWED_ORIGINS="http://localhost:${HEALTH_FRONTEND_PORT},http://localhost:3000" \
  -e EXTRACTION_STUDIO_API_BASE_URL="http://$TENANT-extraction-studio-backend:8090/api/v1/extraction-studio" \
  -e PLATFORM_DOCUMENTS_API_BASE_URL="http://$TENANT-backend:8080/api/v1/documents" \
  -e DOMAIN_KNOWLEDGE_BASE_URL=http://domain-knowledge:8093 \
  -e JWT_SECRET=mySecretKey123456789012345678901234567890 \
  health-backend:latest >/dev/null

docker run -d \
  --name "$TENANT-health-frontend" \
  --network "$DOCKER_NETWORK" \
  --network-alias health-frontend \
  --restart unless-stopped \
  -p "$HEALTH_FRONTEND_PORT:80" \
  project-frontend:latest >/dev/null

echo "[info] waiting for startup..."
sleep 8

for backend_container in \
  "$TENANT-backend" \
  "$TENANT-cargo-backend" \
  "$TENANT-extraction-studio-backend" \
  "$TENANT-health-backend"
do
  docker network connect "$IDENTITY_NETWORK_NAME" "$backend_container" >/dev/null 2>&1 || true
done

docker ps --format '{{.Names}}\t{{.Status}}\t{{.Ports}}' | grep "^${TENANT}\\|^${TENANT}-" || true

echo "[next] deploy stacks from Stack Control UI (or API) after containers are up."
