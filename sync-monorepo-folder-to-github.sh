#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

sync_repo() {
  local src="$1"
  local repo="$2"
  local work
  work="$(mktemp -d)"

  if git ls-remote --heads "git@github.com:harmbruinsapi/${repo}.git" main | grep -q .; then
    git clone -b main "git@github.com:harmbruinsapi/${repo}.git" "$work"
  else
    git init -b main "$work"
    git -C "$work" remote add origin "git@github.com:harmbruinsapi/${repo}.git"
  fi

  find "$work" -mindepth 1 -maxdepth 1 ! -name '.git' -print0 | xargs -0 rm -rf
  rsync -a --delete \
    --exclude='.git/' \
    --exclude='target/' \
    --exclude='node_modules/' \
    --exclude='.scannerwork/' \
    --exclude='.env' \
    --exclude='__pycache__/' \
    --exclude='.sonar/' \
    "${src}/" "${work}/"

  git -C "$work" add -A
  if git -C "$work" diff --cached --quiet; then
    echo "No changes for ${repo}"
  else
    git -C "$work" commit -m "Sync from SynergyTechHub monorepo."
    git -C "$work" push -u origin main
    echo "Pushed ${repo} $(git -C "$work" rev-parse --short HEAD)"
  fi

  rm -rf "$work"
}

sync_user_management_repo() {
  local work
  work="$(mktemp -d)"

  if git ls-remote --heads git@github.com:harmbruinsapi/synergytechhub_user_management.git main | grep -q .; then
    git clone -b main git@github.com:harmbruinsapi/synergytechhub_user_management.git "$work"
  else
    git init -b main "$work"
    git -C "$work" remote add origin git@github.com:harmbruinsapi/synergytechhub_user_management.git
  fi

  find "$work" -mindepth 1 -maxdepth 1 ! -name '.git' -print0 | xargs -0 rm -rf
  mkdir -p "${work}/services"
  rsync -a --delete \
    --exclude='.git/' \
    --exclude='target/' \
    --exclude='node_modules/' \
    --exclude='.scannerwork/' \
    --exclude='.env' \
    --exclude='__pycache__/' \
    "${ROOT_DIR}/services/user-management-service/" "${work}/services/user-management-service/"
  cp "${ROOT_DIR}/pom.xml" "${work}/pom.xml"
  cp "${ROOT_DIR}/checkstyle.xml" "${work}/checkstyle.xml"

  git -C "$work" add -A
  if git -C "$work" diff --cached --quiet; then
    echo "No changes for synergytechhub_user_management"
  else
    git -C "$work" commit -m "Sync user-management service and shared Maven parent from monorepo."
    git -C "$work" push -u origin main
    echo "Pushed synergytechhub_user_management $(git -C "$work" rev-parse --short HEAD)"
  fi

  rm -rf "$work"
}

sync_repo "${ROOT_DIR}/promo-frontend" promo
sync_repo "${ROOT_DIR}/tests" tests
sync_repo "${ROOT_DIR}/tools" tools
sync_repo "${ROOT_DIR}/docs" docs
sync_repo "${ROOT_DIR}/scripts" scripts
sync_repo "${ROOT_DIR}/minisites" minisites
sync_repo "${ROOT_DIR}/infrastructure" infrastructure
sync_user_management_repo
