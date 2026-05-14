#!/usr/bin/env bash

set -euo pipefail

DOMAIN=""
ROUTE_PATH="/cargo-driver"
FRONTEND_ARTIFACT=""
BACKEND_ARTIFACT=""
FRONTEND_CONTAINER=""
BACKEND_CONTAINER=""
ALLOW_FRONTEND_MISMATCH="false"
ALLOW_BACKEND_MISMATCH="false"

usage() {
  cat <<USAGE
Usage:
  predeploy-stack-control-check.sh \
    --domain app.synergytechhub.com \
    --frontend-artifact /path/to/frontend.zip \
    [--backend-artifact /path/to/backend.jar] \
    [--frontend-container synergy-frontend] \
    [--backend-container synergy-backend] \
    [--route-path /cargo-driver]

What it checks:
  1) Frontend artifact main bundle (main.<hash>.js) vs currently served bundle on domain.
  2) Backend artifact SHA256 vs live container /app/app.jar SHA256 (if backend args provided).

Exit codes:
  0 = all checks passed
  2 = mismatch detected
  3 = missing prerequisites or invalid input
USAGE
}

fail() {
  echo "ERROR: $*" >&2
  exit 3
}

need_cmd() {
  local cmd="$1"
  command -v "$cmd" >/dev/null 2>&1 || fail "required command not found: $cmd"
}

sha_file() {
  local path="$1"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$path" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$path" | awk '{print $1}'
  else
    fail "need sha256sum or shasum"
  fi
}

parse_main_js_from_manifest() {
  local manifest_file="$1"
  local from_files
  local from_entrypoints

  from_files="$(grep -Eo '"main\.js"[[:space:]]*:[[:space:]]*"[^"]+"' "$manifest_file" | head -n 1 | sed -E 's/^.*"([^\"]+)"$/\1/' || true)"
  if [[ -n "$from_files" ]]; then
    basename "${from_files%%\?*}"
    return 0
  fi

  from_entrypoints="$(grep -Eo 'main\.[A-Za-z0-9_-]+\.js' "$manifest_file" | head -n 1 || true)"
  if [[ -n "$from_entrypoints" ]]; then
    echo "$from_entrypoints"
    return 0
  fi

  return 1
}

get_artifact_frontend_main_js() {
  local zip_path="$1"
  local tmp_dir
  local manifest
  local main_js

  [[ -f "$zip_path" ]] || fail "frontend artifact not found: $zip_path"
  need_cmd unzip

  tmp_dir="$(mktemp -d)"
  trap 'rm -rf "$tmp_dir"' RETURN

  if unzip -l "$zip_path" | grep -q 'build/asset-manifest.json'; then
    unzip -p "$zip_path" build/asset-manifest.json > "$tmp_dir/asset-manifest.json"
    manifest="$tmp_dir/asset-manifest.json"
  elif unzip -l "$zip_path" | grep -q 'asset-manifest.json'; then
    unzip -p "$zip_path" asset-manifest.json > "$tmp_dir/asset-manifest.json"
    manifest="$tmp_dir/asset-manifest.json"
  else
    manifest=""
  fi

  if [[ -n "$manifest" ]]; then
    main_js="$(parse_main_js_from_manifest "$manifest" || true)"
    if [[ -n "$main_js" ]]; then
      echo "$main_js"
      return 0
    fi
  fi

  main_js="$(unzip -l "$zip_path" | awk '{print $4}' | grep -E '(^|/)static/js/main\.[A-Za-z0-9_-]+\.js$' | head -n 1 | xargs basename || true)"
  [[ -n "$main_js" ]] || fail "could not detect main.<hash>.js inside frontend artifact: $zip_path"
  echo "$main_js"
}

get_live_frontend_main_js() {
  local domain="$1"
  local route_path="$2"
  need_cmd curl

  local html
  local main_js

  html="$(curl -fsSL "https://${domain}${route_path}" || true)"
  main_js="$(echo "$html" | grep -Eo '/static/js/main\.[A-Za-z0-9_-]+\.js' | head -n 1 | xargs basename || true)"

  if [[ -z "$main_js" ]]; then
    html="$(curl -fsSL "https://${domain}/" || true)"
    main_js="$(echo "$html" | grep -Eo '/static/js/main\.[A-Za-z0-9_-]+\.js' | head -n 1 | xargs basename || true)"
  fi

  [[ -n "$main_js" ]] || fail "could not detect live main.<hash>.js from https://${domain}${route_path}"
  echo "$main_js"
}

get_live_backend_sha_from_container() {
  local container="$1"
  need_cmd docker

  local out
  out="$(docker exec "$container" sh -lc '
    jar_path=""
    if [ -f /app/app.jar ]; then
      jar_path="/app/app.jar"
    else
      jar_path="$(find /app /opt /srv -maxdepth 4 -type f -name "*.jar" 2>/dev/null | head -n 1)"
    fi

    if [ -z "$jar_path" ]; then
      exit 1
    fi

    if command -v sha256sum >/dev/null 2>&1; then
      sha256sum "$jar_path" | cut -d" " -f1
    elif command -v shasum >/dev/null 2>&1; then
      shasum -a 256 "$jar_path" | cut -d" " -f1
    elif command -v openssl >/dev/null 2>&1; then
      openssl dgst -sha256 "$jar_path" | awk "{print \$NF}"
    else
      exit 1
    fi
  ' 2>/dev/null || true)"
  [[ -n "$out" ]] || fail "could not read backend JAR SHA from container: $container"
  echo "$out"
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --domain)
      DOMAIN="${2:-}"
      shift 2
      ;;
    --route-path)
      ROUTE_PATH="${2:-}"
      shift 2
      ;;
    --frontend-artifact)
      FRONTEND_ARTIFACT="${2:-}"
      shift 2
      ;;
    --backend-artifact)
      BACKEND_ARTIFACT="${2:-}"
      shift 2
      ;;
    --frontend-container)
      FRONTEND_CONTAINER="${2:-}"
      shift 2
      ;;
    --backend-container)
      BACKEND_CONTAINER="${2:-}"
      shift 2
      ;;
    --allow-frontend-mismatch)
      ALLOW_FRONTEND_MISMATCH="true"
      shift
      ;;
    --allow-backend-mismatch)
      ALLOW_BACKEND_MISMATCH="true"
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      usage
      exit 3
      ;;
  esac
done

[[ -n "$DOMAIN" ]] || fail "--domain is required"
[[ -n "$FRONTEND_ARTIFACT" ]] || fail "--frontend-artifact is required"

frontend_artifact_main_js="$(get_artifact_frontend_main_js "$FRONTEND_ARTIFACT")"
frontend_live_main_js="$(get_live_frontend_main_js "$DOMAIN" "$ROUTE_PATH")"

frontend_match="false"
if [[ "$frontend_artifact_main_js" == "$frontend_live_main_js" ]]; then
  frontend_match="true"
fi

backend_checked="false"
backend_match="unknown"
backend_artifact_sha=""
backend_live_sha=""

if [[ -n "$BACKEND_ARTIFACT" || -n "$BACKEND_CONTAINER" ]]; then
  [[ -n "$BACKEND_ARTIFACT" ]] || fail "--backend-artifact required when checking backend"
  [[ -n "$BACKEND_CONTAINER" ]] || fail "--backend-container required when checking backend"

  [[ -f "$BACKEND_ARTIFACT" ]] || fail "backend artifact not found: $BACKEND_ARTIFACT"
  backend_checked="true"
  backend_artifact_sha="$(sha_file "$BACKEND_ARTIFACT")"
  backend_live_sha="$(get_live_backend_sha_from_container "$BACKEND_CONTAINER")"

  if [[ "$backend_artifact_sha" == "$backend_live_sha" ]]; then
    backend_match="true"
  else
    backend_match="false"
  fi
fi

echo "=== Predeploy Stack Control Check ==="
echo "Domain:                    $DOMAIN"
echo "Route path:                $ROUTE_PATH"
echo "Frontend artifact:         $FRONTEND_ARTIFACT"
echo "Frontend artifact main.js: $frontend_artifact_main_js"
echo "Live frontend main.js:     $frontend_live_main_js"
echo "Frontend match:            $frontend_match"

if [[ "$backend_checked" == "true" ]]; then
  echo "Backend artifact:          $BACKEND_ARTIFACT"
  echo "Backend container:         $BACKEND_CONTAINER"
  echo "Backend artifact SHA256:   $backend_artifact_sha"
  echo "Live backend SHA256:       $backend_live_sha"
  echo "Backend match:             $backend_match"
else
  echo "Backend check:             skipped"
fi

mismatch=0
if [[ "$frontend_match" != "true" && "$ALLOW_FRONTEND_MISMATCH" != "true" ]]; then
  mismatch=1
fi
if [[ "$backend_checked" == "true" && "$backend_match" != "true" && "$ALLOW_BACKEND_MISMATCH" != "true" ]]; then
  mismatch=1
fi

if [[ "$mismatch" -ne 0 ]]; then
  echo ""
  echo "Result: MISMATCH detected."
  echo "Do not assign/deploy these artifacts in Stack Control yet."
  exit 2
fi

echo ""
echo "Result: OK - safe to proceed with Stack Control assignment."
