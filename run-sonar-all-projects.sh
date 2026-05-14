#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ -f "${ROOT_DIR}/.env.sonar" ]]; then
  set -a
  # shellcheck disable=SC1091
  source "${ROOT_DIR}/.env.sonar"
  set +a
fi

SONAR_HOST_URL="${SONAR_HOST_URL:-http://51.75.117.165:9000}"

if [[ -z "${SONAR_TOKEN:-}" ]]; then
  echo "SONAR_TOKEN is required. Set it in .env.sonar or export it before running this script." >&2
  exit 1
fi

MVN_SKIP_QUALITY=(
  -DskipTests
  -Dmaven.test.skip=true
  -Dspotless.check.skip=true
  -Dcheckstyle.skip=true
  -Djacoco.skip=true
)

SONAR_COMMON=(
  -Dsonar.host.url="$SONAR_HOST_URL"
  -Dsonar.token="$SONAR_TOKEN"
  -Dsonar.qualitygate.wait=false
)

scan_java() {
  local project_key="$1"
  local project_name="$2"
  local pom_path="$3"

  echo "Analyzing Java project ${project_key} (${pom_path})"
  if mvn -f "${ROOT_DIR}/${pom_path}" "${MVN_SKIP_QUALITY[@]}" compile sonar:sonar \
    -Dsonar.projectKey="${project_key}" \
    -Dsonar.projectName="${project_name}" \
    "${SONAR_COMMON[@]}"; then
    echo "Uploaded ${project_key}"
  else
    echo "Failed ${project_key}" >&2
    return 1
  fi
}

scan_frontend() {
  local project_key="$1"
  local project_name="$2"
  local project_dir="$3"

  echo "Analyzing frontend project ${project_key} (${project_dir})"
  if (
    cd "${ROOT_DIR}/${project_dir}"
    npx --yes sonar-scanner \
      -Dsonar.projectKey="${project_key}" \
      -Dsonar.projectName="${project_name}" \
      -Dsonar.projectBaseDir=. \
      -Dsonar.sources=src \
      -Dsonar.exclusions=**/node_modules/**,**/build/**,**/dist/**,**/*.test.js,**/*.spec.js,**/*.test.jsx,**/*.spec.jsx \
      -Dsonar.sourceEncoding=UTF-8 \
      "${SONAR_COMMON[@]}"
  ); then
    echo "Uploaded ${project_key}"
  else
    echo "Failed ${project_key}" >&2
    return 1
  fi
}

failures=0

scan_java synergytechhub-main-backend "SynergyTechHub Main Backend" main-backend/pom.xml || failures=$((failures + 1))
scan_java synergytechhub-user-management "SynergyTechHub User Management" services/user-management-service/pom.xml || failures=$((failures + 1))
scan_java synergytechhub-domain-knowledge "SynergyTechHub Domain Knowledge" services/domain-knowledge-service/pom.xml || failures=$((failures + 1))
scan_java synergytechhub-extraction-backend "SynergyTechHub Extraction Studio Backend" extraction-studio/extraction-studio-backend/pom.xml || failures=$((failures + 1))
scan_java synergytechhub-cargo-backend "SynergyTechHub Cargo Backend" cargo/cargo-backend/pom.xml || failures=$((failures + 1))
scan_java synergytechhub-health-backend "SynergyTechHub Health Backend" health/health-backend/pom.xml || failures=$((failures + 1))

scan_frontend synergytechhub-main-frontend "SynergyTechHub Main Frontend" main-frontend || failures=$((failures + 1))
scan_frontend synergytechhub-promo-frontend "SynergyTechHub Promo Frontend" promo-frontend || failures=$((failures + 1))
scan_frontend synergytechhub-extraction-frontend "SynergyTechHub Extraction Studio Frontend" extraction-studio/extraction-studio-frontend || failures=$((failures + 1))
scan_frontend synergytechhub-health-frontend "SynergyTechHub Health Frontend" health/health-frontend || failures=$((failures + 1))

echo "Analyzing legacy aggregate project Zayvon2"
if (
  cd "${ROOT_DIR}"
  npx --yes sonar-scanner \
    -Dsonar.projectKey=Zayvon2 \
    -Dsonar.projectName="SynergyTechHub Monorepo" \
    -Dsonar.projectBaseDir=. \
    "${SONAR_COMMON[@]}"
); then
  echo "Uploaded Zayvon2"
else
  echo "Failed Zayvon2" >&2
  failures=$((failures + 1))
fi

if [[ "${failures}" -gt 0 ]]; then
  echo "${failures} SonarQube project upload(s) failed." >&2
  exit 1
fi

echo "All SonarQube project analyses uploaded."
