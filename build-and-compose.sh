#!/bin/bash

# ═══════════════════════════════════════════════════════════════════
# SYNERGYTECHHUB - BUILD & COMPOSE HELPER
# ═══════════════════════════════════════════════════════════════════

set -e

WORKSPACE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
BACKEND_DIR="$WORKSPACE/main-backend"
FRONTEND_DIR="$WORKSPACE/main-frontend"

# KMS/HSM mode abstraction used by all backend stacks.
# - mock/local/softhsm2 -> local envelope key wrapping (dev)
# - cloudhsm/aws -> AWS KMS path (CloudHSM-backed when using a custom key store)
# - azure -> Azure Key Vault / Managed HSM wrap/unwrap
# - ovh/ovhkms -> OVH KMS REST + mTLS certificate
# - none -> disabled envelope mode
HSM_MODE=${HSM_MODE:-mock}

case "${HSM_MODE,,}" in
	mock|local|softhsm|softhsm2)
		export DOCUMENT_KMS_ENABLED=${DOCUMENT_KMS_ENABLED:-true}
		export DOCUMENT_KMS_PROVIDER=${DOCUMENT_KMS_PROVIDER:-mock}
		if [[ -z "${DOCUMENT_KMS_LOCAL_MASTER_KEY:-}" ]]; then
			DOCUMENT_KMS_LOCAL_MASTER_KEY=$(openssl rand -base64 32)
			export DOCUMENT_KMS_LOCAL_MASTER_KEY
		fi
		;;
	cloudhsm|aws)
		export DOCUMENT_KMS_ENABLED=${DOCUMENT_KMS_ENABLED:-true}
		export DOCUMENT_KMS_PROVIDER=${DOCUMENT_KMS_PROVIDER:-cloudhsm}
		;;
	azure)
		export DOCUMENT_KMS_ENABLED=${DOCUMENT_KMS_ENABLED:-true}
		export DOCUMENT_KMS_PROVIDER=${DOCUMENT_KMS_PROVIDER:-azure}
		;;
	ovh|ovhkms)
		export DOCUMENT_KMS_ENABLED=${DOCUMENT_KMS_ENABLED:-true}
		export DOCUMENT_KMS_PROVIDER=${DOCUMENT_KMS_PROVIDER:-ovhkms}
		export DOCUMENT_KMS_OVH_KMS_ID=${DOCUMENT_KMS_OVH_KMS_ID:-530a2e8b-b6e3-4dfb-9606-031e5a1a7f26}
		export DOCUMENT_KMS_OVH_ENDPOINT=${DOCUMENT_KMS_OVH_ENDPOINT:-https://eu-west-gra.okms.ovh.net}
		export DOCUMENT_KMS_OVH_CERT_PATH=${DOCUMENT_KMS_OVH_CERT_PATH:-/app/config/kms-certs/ovh-kms-client.crt}
		export DOCUMENT_KMS_OVH_KEY_PATH=${DOCUMENT_KMS_OVH_KEY_PATH:-/app/config/kms-certs/ovh-kms-client.key}
		;;
	none)
		export DOCUMENT_KMS_ENABLED=${DOCUMENT_KMS_ENABLED:-false}
		export DOCUMENT_KMS_PROVIDER=${DOCUMENT_KMS_PROVIDER:-none}
		;;
	*)
		echo "❌ Unsupported HSM_MODE='$HSM_MODE'"
		echo "   Allowed values: mock | local | softhsm2 | cloudhsm | aws | azure | ovh | ovhkms | none"
		exit 1
		;;
esac

echo "🔨 SYNERGYTECHHUB BUILD & COMPOSE"
echo "════════════════════════════════════════════════════════════════"
echo "🔐 HSM/KMS mode: ${HSM_MODE} (provider=${DOCUMENT_KMS_PROVIDER}, enabled=${DOCUMENT_KMS_ENABLED})"

# 1. Build Backend with Maven
echo ""
echo "📦 Building Backend (Maven)..."
cd "$BACKEND_DIR"
mvn clean install -Dmaven.test.skip=true -q
echo "✅ Backend build complete"

# 2. Build Frontend with npm
echo ""
echo "📦 Building Frontend (npm)..."
cd "$FRONTEND_DIR"
npm run build 2>&1 | tail -5
echo "✅ Frontend build complete"

# 3. Docker Compose
echo ""
echo "🐳 Starting Docker Compose..."
cd "$WORKSPACE"
docker compose up -d

echo ""
echo "════════════════════════════════════════════════════════════════"
echo "✅ BUILD & DEPLOYMENT COMPLETE"
echo ""
echo "📊 SERVICE STATUS:"
docker compose ps
echo ""
echo "🌐 ENDPOINTS:"
echo "   Frontend:  http://localhost:3000"
echo "   Backend:   http://localhost:8080"
echo "   Database:  localhost:5432"
echo ""
echo "📋 LOGS:"
echo "   docker compose logs -f backend"
echo "   docker compose logs -f frontend"
echo ""
