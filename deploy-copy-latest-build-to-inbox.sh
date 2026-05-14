#!/usr/bin/env bash

set -euo pipefail

WORKSPACE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FRONTEND_BUILD_DIR="$WORKSPACE/main-frontend/build"
BACKEND_TARGET_DIR="$WORKSPACE/main-backend/target"
FRONTEND_INBOX="/opt/synergy-artifact-inbox/frontend"
BACKEND_INBOX="/opt/synergy-artifact-inbox/backend"
SERVER_PACKAGES_DIR="/home/ubuntu/server-packages"
TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
SEMVER_BUILD="$(date +%Y.%-m.%d%H%M%S)"

# Optional naming controls.
# Examples:
#   export RELEASE_SLUG="cargo-driver-ui-modernization"
#   export FRONTEND_ARTIFACT_NAME="cargo-driver-ui-modernization-frontend"
#   export BACKEND_ARTIFACT_NAME="cargo-driver-ui-modernization-backend"
#   export USE_BASELINE_ARTIFACT_NAMES="true"
#
# Optional workspace bundles for Stack Control (after building those modules — see scripts/build-stack-control-artifacts.sh):
#   PACKAGE_WORKSPACE_SERVICES=true   → domain-knowledge + user-management backend JARs only (legacy).
#   PACKAGE_WORKSPACE_ARTIFACTS=true  → all in-repo backends/frontends below + optional clone paths when present.
# Clone paths (override with env): HEALTH_BACKEND_TARGET, CARGO_BACKEND_TARGET, EXTRACTION_BACKEND_TARGET, etc.
RELEASE_SLUG="${RELEASE_SLUG:-}"
FRONTEND_ARTIFACT_NAME="${FRONTEND_ARTIFACT_NAME:-}"
BACKEND_ARTIFACT_NAME="${BACKEND_ARTIFACT_NAME:-}"
USE_BASELINE_ARTIFACT_NAMES="${USE_BASELINE_ARTIFACT_NAMES:-false}"
BACKEND_JAR_OVERRIDE="${BACKEND_JAR_OVERRIDE:-}"

# Optional: comma-separated markers that must exist in the built frontend main bundle.
# Example:
#   export REQUIRED_FRONTEND_MARKERS="cargo_driver_language,Customer Cargo Locator"
REQUIRED_FRONTEND_MARKERS="${REQUIRED_FRONTEND_MARKERS:-}"

resolve_backend_jar() {
  local newest

  if [[ -n "$BACKEND_JAR_OVERRIDE" ]]; then
    if [[ ! -f "$BACKEND_JAR_OVERRIDE" ]]; then
      echo "Error: BACKEND_JAR_OVERRIDE does not exist: $BACKEND_JAR_OVERRIDE" >&2
      exit 1
    fi
    echo "$BACKEND_JAR_OVERRIDE"
    return 0
  fi

  newest="$(find "$BACKEND_TARGET_DIR" -maxdepth 1 -type f -name '*.jar' \
    ! -name '*sources.jar' ! -name '*javadoc.jar' ! -name '*.original' \
    -printf '%T@ %p\n' 2>/dev/null | sort -nr | head -n 1 | cut -d' ' -f2-)"

  if [[ -z "$newest" ]]; then
    echo "Error: no backend JAR found in $BACKEND_TARGET_DIR" >&2
    echo "Run backend build first: cd main-backend && mvn package -DskipTests" >&2
    exit 1
  fi

  echo "$newest"
}

require_cmd() {
  local cmd="$1"
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Error: required command '$cmd' is not installed." >&2
    exit 1
  fi
}

require_any_cmd() {
  local found=""
  for cmd in "$@"; do
    if command -v "$cmd" >/dev/null 2>&1; then
      found="$cmd"
      break
    fi
  done
  if [[ -z "$found" ]]; then
    echo "Error: none of the required commands are installed: $*" >&2
    exit 1
  fi
  echo "$found"
}

slugify() {
  local value="$1"
  value="$(printf '%s' "$value" | tr '[:upper:]' '[:lower:]')"
  value="$(printf '%s' "$value" | sed -E 's/[^a-z0-9]+/-/g; s/^-+//; s/-+$//; s/-{2,}/-/g')"
  printf '%s' "$value"
}

# Stack Control artifact names for optional bundles: prefix with slugified RELEASE_SLUG when set.
prefixed_artifact_base() {
  local short="$1"
  if [[ -n "${RELEASE_SLUG:-}" ]]; then
    printf '%s-%s\n' "$(slugify "$RELEASE_SLUG")" "$short"
  else
    printf '%s\n' "$short"
  fi
}

find_frontend_main_js() {
  local main_js
  main_js="$(find "$FRONTEND_BUILD_DIR/static/js" -maxdepth 1 -type f -name 'main.*.js' ! -name '*.js.map' | head -n 1 || true)"
  if [[ -z "$main_js" ]]; then
    echo "Error: frontend main bundle not found under $FRONTEND_BUILD_DIR/static/js" >&2
    exit 1
  fi
  echo "$main_js"
}

validate_frontend_markers() {
  local bundle_path="$1"
  local markers_csv="$2"

  if [[ -z "$markers_csv" ]]; then
    return 0
  fi

  # Derive the static/js directory so we can search across all chunks, not
  # just the main bundle. Code-split routes (lazy-loaded) land in numbered
  # chunk files, not in main.*.js.
  local js_dir
  js_dir="$(dirname "$bundle_path")"

  local missing=0
  IFS=',' read -r -a markers <<< "$markers_csv"
  for raw in "${markers[@]}"; do
    local marker
    marker="$(echo "$raw" | xargs)"
    [[ -z "$marker" ]] && continue
    # First try the main bundle; fall back to all *.js files in the same dir.
    if ! grep -Fq "$marker" "$bundle_path" 2>/dev/null; then
      if ! grep -rFq "$marker" "$js_dir" 2>/dev/null; then
        echo "Error: required marker not found in frontend bundle: $marker" >&2
        missing=1
      else
        echo "Info: marker '$marker' found in a lazy-loaded chunk (not main bundle) — OK" >&2
      fi
    fi
  done

  if [[ "$missing" -ne 0 ]]; then
    echo "Hint: rebuild frontend and ensure the expected route/component is included in the production bundle." >&2
    exit 1
  fi
}

# Use sudo automatically when /opt is not writable by current user.
SUDO=""
if [[ "$EUID" -ne 0 ]]; then
  if [[ -d "/opt/synergy-artifact-inbox" ]]; then
    if [[ ! -w "/opt/synergy-artifact-inbox" ]]; then
      if command -v sudo >/dev/null 2>&1; then
        SUDO="sudo"
      else
        echo "Error: /opt/synergy-artifact-inbox is not writable and sudo is unavailable." >&2
        exit 1
      fi
    fi
  else
    if command -v sudo >/dev/null 2>&1; then
      SUDO="sudo"
    else
      echo "Error: need permission to create /opt/synergy-artifact-inbox and sudo is unavailable." >&2
      exit 1
    fi
  fi
fi

require_cmd zip
require_cmd grep

SHA_CMD="$(require_any_cmd sha256sum shasum)"

if [[ "$SHA_CMD" == "shasum" ]]; then
  sha_file() {
    shasum -a 256 "$1" | awk '{print $1}'
  }
else
  sha_file() {
    sha256sum "$1" | awk '{print $1}'
  }
fi

if [[ ! -d "$FRONTEND_BUILD_DIR" ]]; then
  echo "Error: frontend build directory not found at $FRONTEND_BUILD_DIR" >&2
  echo "Run frontend build first: cd main-frontend && npm run build" >&2
  exit 1
fi

BACKEND_JAR_SRC="$(resolve_backend_jar)"

DEFAULT_RELEASE_SLUG="$(slugify "$RELEASE_SLUG")"
if [[ -z "$DEFAULT_RELEASE_SLUG" ]]; then
  DEFAULT_RELEASE_SLUG="stack-control-release"
fi

if [[ "${USE_BASELINE_ARTIFACT_NAMES,,}" == "true" ]]; then
  FRONTEND_ARTIFACT_NAME="${FRONTEND_ARTIFACT_NAME:-synergy-frontend}"
  BACKEND_ARTIFACT_NAME="${BACKEND_ARTIFACT_NAME:-synergy-backend}"
else
  FRONTEND_ARTIFACT_NAME="${FRONTEND_ARTIFACT_NAME:-${DEFAULT_RELEASE_SLUG}-frontend}"
  BACKEND_ARTIFACT_NAME="${BACKEND_ARTIFACT_NAME:-${DEFAULT_RELEASE_SLUG}-backend}"
fi

FRONTEND_ZIP_BASENAME="${FRONTEND_ARTIFACT_NAME}-${SEMVER_BUILD}.zip"
BACKEND_JAR_BASENAME="${BACKEND_ARTIFACT_NAME}-${SEMVER_BUILD}.jar"

FRONTEND_MAIN_JS="$(find_frontend_main_js)"
FRONTEND_MAIN_JS_BASENAME="$(basename "$FRONTEND_MAIN_JS")"
validate_frontend_markers "$FRONTEND_MAIN_JS" "$REQUIRED_FRONTEND_MARKERS"

TEMP_DIR="$(mktemp -d)"
TEMP_FRONTEND_ZIP="$TEMP_DIR/$FRONTEND_ZIP_BASENAME"
TEMP_BACKEND_JAR="$TEMP_DIR/$BACKEND_JAR_BASENAME"

# Keep artifact naming and metadata deterministic for Stack Control uploads.
cp "$BACKEND_JAR_SRC" "$TEMP_BACKEND_JAR"

# Zip the current frontend build output as a single deployable artifact.
(
  cd "$WORKSPACE/main-frontend"
  zip -qr "$TEMP_FRONTEND_ZIP" build
)

$SUDO mkdir -p "$FRONTEND_INBOX" "$BACKEND_INBOX" "$SERVER_PACKAGES_DIR"

FRONTEND_DEST="$FRONTEND_INBOX/$FRONTEND_ZIP_BASENAME"
BACKEND_DEST="$BACKEND_INBOX/$BACKEND_JAR_BASENAME"
SERVER_FRONTEND_DEST="$SERVER_PACKAGES_DIR/$FRONTEND_ZIP_BASENAME"
SERVER_BACKEND_DEST="$SERVER_PACKAGES_DIR/$BACKEND_JAR_BASENAME"

$SUDO cp "$TEMP_FRONTEND_ZIP" "$FRONTEND_DEST"
$SUDO cp "$TEMP_BACKEND_JAR" "$BACKEND_DEST"
$SUDO cp "$TEMP_FRONTEND_ZIP" "$SERVER_FRONTEND_DEST"
$SUDO cp "$TEMP_BACKEND_JAR" "$SERVER_BACKEND_DEST"

# Optional: stage extra workspace artifacts for Stack Control (import via /api/stack-control/artifacts/import-staged).
PACKAGE_WORKSPACE_SERVICES="${PACKAGE_WORKSPACE_SERVICES:-false}"
PACKAGE_WORKSPACE_ARTIFACTS="${PACKAGE_WORKSPACE_ARTIFACTS:-false}"

stage_workspace_extra_jar() {
  local src_dir="$1"
  local short_artifact_name="$2"
  local hint="$3"
  local artifact_base
  artifact_base="$(prefixed_artifact_base "$short_artifact_name")"
  if [[ ! -d "$src_dir" ]]; then
    echo "Info: workspace bundle: skip $hint (missing $src_dir)" >&2
    return 0
  fi
  local newest
  newest="$(find "$src_dir" -maxdepth 1 -type f -name '*.jar' \
    ! -name '*sources.jar' ! -name '*javadoc.jar' ! -name '*.original' \
    -printf '%T@ %p\n' 2>/dev/null | sort -nr | head -n 1 | cut -d' ' -f2-)"
  if [[ -z "$newest" ]]; then
    echo "Info: workspace bundle: no jar under $src_dir ($hint); build that module first." >&2
    return 0
  fi
  local dest_name="${artifact_base}-${SEMVER_BUILD}.jar"
  local sha
  sha="$(sha_file "$newest")"
  $SUDO cp "$newest" "$BACKEND_INBOX/$dest_name"
  echo "$sha  $dest_name" | $SUDO tee "$BACKEND_INBOX/$dest_name.sha256" >/dev/null
  $SUDO cp "$BACKEND_INBOX/$dest_name" "$SERVER_PACKAGES_DIR/$dest_name"
  echo "$sha  $dest_name" | $SUDO tee "$SERVER_PACKAGES_DIR/$dest_name.sha256" >/dev/null
  echo "Extra backend staged ($hint): $BACKEND_INBOX/$dest_name — import as artifactName: ${artifact_base}"
}

stage_workspace_frontend_zip() {
  local build_dir="$1"
  local short_artifact_name="$2"
  local hint="$3"
  local artifact_base
  artifact_base="$(prefixed_artifact_base "$short_artifact_name")"
  if [[ ! -d "$build_dir" ]]; then
    echo "Info: workspace bundle: skip frontend zip $hint (missing $build_dir)" >&2
    return 0
  fi
  local dest_name="${artifact_base}-${SEMVER_BUILD}.zip"
  # Do not use mktemp for the zip path: an empty pre-created file makes zip(1) try to update a "corrupt" archive.
  local tmp_zip
  tmp_zip="/tmp/ws-fe-${TIMESTAMP}-$$.zip"
  rm -f "$tmp_zip"
  (
    cd "$(dirname "$build_dir")"
    zip -qr "$tmp_zip" "$(basename "$build_dir")"
  )
  local sha
  sha="$(sha_file "$tmp_zip")"
  $SUDO cp "$tmp_zip" "$FRONTEND_INBOX/$dest_name"
  rm -f "$tmp_zip"
  echo "$sha  $dest_name" | $SUDO tee "$FRONTEND_INBOX/$dest_name.sha256" >/dev/null
  $SUDO cp "$FRONTEND_INBOX/$dest_name" "$SERVER_PACKAGES_DIR/$dest_name"
  echo "$sha  $dest_name" | $SUDO tee "$SERVER_PACKAGES_DIR/$dest_name.sha256" >/dev/null
  echo "Extra frontend staged ($hint): $FRONTEND_INBOX/$dest_name — import as artifactName: ${artifact_base}"
}

stage_promotion_next_zip() {
  local promo_root="$WORKSPACE/promo-frontend"
  local short_name="promotion-frontend"
  local artifact_base
  artifact_base="$(prefixed_artifact_base "$short_name")"
  if [[ ! -d "$promo_root/.next" ]]; then
    echo "Info: workspace bundle: skip promotion site (missing $promo_root/.next); run npm run build in promo-frontend" >&2
    return 0
  fi
  local dest_name="${artifact_base}-${SEMVER_BUILD}.zip"
  local tmp_zip
  tmp_zip="/tmp/promo-fe-${TIMESTAMP}-$$.zip"
  rm -f "$tmp_zip"
  (
    cd "$promo_root"
    zip -qr "$tmp_zip" .next public package.json package-lock.json next.config.js
  )
  local sha
  sha="$(sha_file "$tmp_zip")"
  $SUDO cp "$tmp_zip" "$FRONTEND_INBOX/$dest_name"
  rm -f "$tmp_zip"
  echo "$sha  $dest_name" | $SUDO tee "$FRONTEND_INBOX/$dest_name.sha256" >/dev/null
  $SUDO cp "$FRONTEND_INBOX/$dest_name" "$SERVER_PACKAGES_DIR/$dest_name"
  echo "$sha  $dest_name" | $SUDO tee "$SERVER_PACKAGES_DIR/$dest_name.sha256" >/dev/null
  echo "Extra frontend staged (promotion Next.js): $FRONTEND_INBOX/$dest_name — import as artifactName: ${artifact_base}"
}

if [[ "${PACKAGE_WORKSPACE_ARTIFACTS,,}" == "true" ]] || [[ "${PACKAGE_WORKSPACE_SERVICES,,}" == "true" ]]; then
  if [[ "${PACKAGE_WORKSPACE_ARTIFACTS,,}" == "true" ]]; then
    echo "Packaging workspace artifacts (full list; external repos only if paths exist)…"
    stage_workspace_extra_jar "$WORKSPACE/services/domain-knowledge-service/target" "domain-knowledge-backend" "domain-knowledge-service"
    stage_workspace_extra_jar "$WORKSPACE/services/user-management-service/target" "user-management-backend" "user-management-service"
    stage_workspace_extra_jar "$WORKSPACE/ventus/ventus-backend/target" "ventus-backend" "ventus-backend"
    stage_workspace_frontend_zip "$WORKSPACE/ventus/ventus-frontend/build" "ventus-frontend" "ventus-frontend"
    stage_promotion_next_zip

    HEALTH_BACKEND_TARGET="${HEALTH_BACKEND_TARGET:-$WORKSPACE/health/health-backend/target}"
    HEALTH_FRONTEND_BUILD="${HEALTH_FRONTEND_BUILD:-$WORKSPACE/health/health-frontend/build}"
    CARGO_BACKEND_TARGET="${CARGO_BACKEND_TARGET:-$WORKSPACE/cargo/cargo-backend/target}"
    CARGO_FRONTEND_BUILD="${CARGO_FRONTEND_BUILD:-$WORKSPACE/cargo/cargo-frontend/build}"
    EXTRACTION_BACKEND_TARGET="${EXTRACTION_BACKEND_TARGET:-$WORKSPACE/extraction-studio/extraction-studio-backend/target}"
    EXTRACTION_FRONTEND_BUILD="${EXTRACTION_FRONTEND_BUILD:-}"
    if [[ -z "$EXTRACTION_FRONTEND_BUILD" ]]; then
      if [[ -d "$WORKSPACE/extraction-studio/extraction-studio-frontend/dist" ]]; then
        EXTRACTION_FRONTEND_BUILD="$WORKSPACE/extraction-studio/extraction-studio-frontend/dist"
      elif [[ -d "$WORKSPACE/extraction-studio/extraction-studio-frontend/build" ]]; then
        EXTRACTION_FRONTEND_BUILD="$WORKSPACE/extraction-studio/extraction-studio-frontend/build"
      else
        EXTRACTION_FRONTEND_BUILD="$WORKSPACE/extraction-studio/extraction-studio-frontend/dist"
      fi
    fi

    stage_workspace_extra_jar "$HEALTH_BACKEND_TARGET" "health-backend" "health-backend (clone health-repo if missing)"
    stage_workspace_frontend_zip "$HEALTH_FRONTEND_BUILD" "health-frontend" "health-frontend"
    stage_workspace_extra_jar "$CARGO_BACKEND_TARGET" "cargo-backend" "cargo-backend (clone cargo-repo if missing)"
    stage_workspace_frontend_zip "$CARGO_FRONTEND_BUILD" "cargo-frontend" "cargo-frontend"
    stage_workspace_extra_jar "$EXTRACTION_BACKEND_TARGET" "extraction-studio-backend" "extraction-studio-backend (clone synergytechhub_extraction_studio if missing)"
    stage_workspace_frontend_zip "$EXTRACTION_FRONTEND_BUILD" "extraction-studio-frontend" "extraction-studio-frontend"
  else
    echo "Packaging workspace service JARs only (domain-knowledge + user-management)…"
    stage_workspace_extra_jar "$WORKSPACE/services/domain-knowledge-service/target" "domain-knowledge-backend" "domain-knowledge-service"
    stage_workspace_extra_jar "$WORKSPACE/services/user-management-service/target" "user-management-backend" "user-management-service"
  fi
fi

FRONTEND_SHA="$(sha_file "$TEMP_FRONTEND_ZIP")"
BACKEND_SHA="$(sha_file "$TEMP_BACKEND_JAR")"

FRONTEND_SHA_FILE="$FRONTEND_DEST.sha256"
BACKEND_SHA_FILE="$BACKEND_DEST.sha256"
SERVER_FRONTEND_SHA_FILE="$SERVER_FRONTEND_DEST.sha256"
SERVER_BACKEND_SHA_FILE="$SERVER_BACKEND_DEST.sha256"

echo "$FRONTEND_SHA  $(basename "$FRONTEND_DEST")" | $SUDO tee "$FRONTEND_SHA_FILE" >/dev/null
echo "$BACKEND_SHA  $(basename "$BACKEND_DEST")" | $SUDO tee "$BACKEND_SHA_FILE" >/dev/null
echo "$FRONTEND_SHA  $(basename "$SERVER_FRONTEND_DEST")" | $SUDO tee "$SERVER_FRONTEND_SHA_FILE" >/dev/null
echo "$BACKEND_SHA  $(basename "$SERVER_BACKEND_DEST")" | $SUDO tee "$SERVER_BACKEND_SHA_FILE" >/dev/null

MANIFEST_FILE="$SERVER_PACKAGES_DIR/stack-control-release-${TIMESTAMP}.json"
cat > "$TEMP_DIR/manifest.json" <<MANIFEST
{
  "createdAt": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "timestamp": "$TIMESTAMP",
  "semverBuild": "$SEMVER_BUILD",
  "frontend": {
    "artifactName": "$FRONTEND_ARTIFACT_NAME",
    "fileName": "$FRONTEND_ZIP_BASENAME",
    "mainJs": "$FRONTEND_MAIN_JS_BASENAME",
    "sha256": "$FRONTEND_SHA"
  },
  "backend": {
    "artifactName": "$BACKEND_ARTIFACT_NAME",
    "fileName": "$BACKEND_JAR_BASENAME",
    "sourceJar": "$(basename "$BACKEND_JAR_SRC")",
    "sha256": "$BACKEND_SHA"
  },
  "destinations": {
    "frontendInbox": "$FRONTEND_DEST",
    "backendInbox": "$BACKEND_DEST",
    "serverFrontend": "$SERVER_FRONTEND_DEST",
    "serverBackend": "$SERVER_BACKEND_DEST"
  }
}
MANIFEST
$SUDO cp "$TEMP_DIR/manifest.json" "$MANIFEST_FILE"

rm -f "$TEMP_FRONTEND_ZIP" "$TEMP_BACKEND_JAR"
rmdir "$TEMP_DIR" 2>/dev/null || true

echo "Copied frontend ZIP to: $FRONTEND_DEST"
echo "Copied backend JAR to:   $BACKEND_DEST"
echo "Copied frontend ZIP to: $SERVER_FRONTEND_DEST"
echo "Copied backend JAR to:   $SERVER_BACKEND_DEST"
echo "Frontend SHA256: $FRONTEND_SHA"
echo "Backend SHA256:  $BACKEND_SHA"
echo "Backend source JAR: $(basename "$BACKEND_JAR_SRC")"
echo "Release manifest: $MANIFEST_FILE"
echo ""
echo "Stack Control upload hint:"
echo "- Upload $FRONTEND_ZIP_BASENAME as frontend artifact"
echo "- Upload $BACKEND_JAR_BASENAME as backend artifact"
echo ""
echo "Artifact names:"
echo "- Frontend artifactName: $FRONTEND_ARTIFACT_NAME"
echo "- Backend artifactName:  $BACKEND_ARTIFACT_NAME"
