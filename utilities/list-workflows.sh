#!/bin/bash
# List available GitHub Actions workflows
# Usage: ./list-workflows.sh

set -e

GITHUB_TOKEN="${GITHUB_TOKEN:-}"
REPO="harmbruinsapi/synergytechhub"

if [ -z "$GITHUB_TOKEN" ]; then
    echo "❌ Error: GITHUB_TOKEN environment variable is not set"
    exit 1
fi

echo "=========================================="
echo "📋 Available GitHub Actions Workflows"
echo "=========================================="

curl -s \
    -H "Accept: application/vnd.github+json" \
    -H "Authorization: Bearer $GITHUB_TOKEN" \
    -H "X-GitHub-Api-Version: 2022-11-28" \
    "https://api.github.com/repos/$REPO/actions/workflows" \
    | jq -r '.workflows[] | "\(.name) - \(.path)"'

echo ""
echo "=========================================="
