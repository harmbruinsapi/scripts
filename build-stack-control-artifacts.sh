#!/usr/bin/env bash
# Builds all in-repository artifacts that copy-latest-build-to-inbox.sh can stage
# when PACKAGE_WORKSPACE_ARTIFACTS=true. Extraction studio, health, and cargo stacks
# are built from separate clones; set HEALTH_*, CARGO_*, EXTRACTION_* paths and build there, or use Docker.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "== main-frontend =="
(cd "$ROOT/main-frontend" && (npm ci 2>/dev/null || npm install) && npm run build)

echo "== main-backend =="
(cd "$ROOT/main-backend" && mvn -q package -DskipTests)

echo "== workspace pom (domain-knowledge + user-management) =="
(cd "$ROOT" && mvn -q -f pom.xml package -DskipTests)

echo "== ventus-backend =="
(cd "$ROOT/ventus/ventus-backend" && mvn -q package -DskipTests)

echo "== ventus-frontend =="
(cd "$ROOT/ventus/ventus-frontend" && (npm ci 2>/dev/null || npm install) && npm run build)

echo "== promo-frontend (promotion site) =="
(cd "$ROOT/promo-frontend" && (npm ci 2>/dev/null || npm install) && npm run build)

echo ""
echo "Done. Optional: build health/, cargo/, extraction-studio/ clones, then run:"
echo "  RELEASE_SLUG=<your-release> PACKAGE_WORKSPACE_ARTIFACTS=true ./copy-latest-build-to-inbox.sh"
