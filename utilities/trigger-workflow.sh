#!/bin/bash
# Script to trigger GitHub Actions workflows from SSH
# Usage: ./trigger-workflow.sh <workflow-name> [branch]

set -e

WORKFLOW_NAME="${1:-deploy-with-nginx.yml}"
BRANCH="${2:-main}"
GITHUB_TOKEN="${GITHUB_TOKEN:-}"
REPO="harmbruinsapi/synergytechhub"

if [ -z "$GITHUB_TOKEN" ]; then
    echo "❌ Error: GITHUB_TOKEN environment variable is not set"
    echo ""
    echo "To create a token:"
    echo "1. Go to: https://github.com/settings/tokens"
    echo "2. Click 'Generate new token (classic)'"
    echo "3. Select scopes: 'repo' and 'workflow'"
    echo "4. Copy the token and set it:"
    echo "   export GITHUB_TOKEN='your_token_here'"
    echo ""
    exit 1
fi

echo "=========================================="
echo "🚀 Triggering GitHub Actions Workflow"
echo "=========================================="
echo "Repository: $REPO"
echo "Workflow: $WORKFLOW_NAME"
echo "Branch: $BRANCH"
echo ""

RESPONSE=$(curl -s -w "\n%{http_code}" \
    -X POST \
    -H "Accept: application/vnd.github+json" \
    -H "Authorization: Bearer $GITHUB_TOKEN" \
    -H "X-GitHub-Api-Version: 2022-11-28" \
    "https://api.github.com/repos/$REPO/actions/workflows/$WORKFLOW_NAME/dispatches" \
    -d "{\"ref\":\"$BRANCH\"}")

HTTP_CODE=$(echo "$RESPONSE" | tail -n1)
BODY=$(echo "$RESPONSE" | head -n-1)

if [ "$HTTP_CODE" = "204" ]; then
    echo "✅ Workflow triggered successfully!"
    echo ""
    echo "View workflow runs at:"
    echo "https://github.com/$REPO/actions"
else
    echo "❌ Failed to trigger workflow"
    echo "HTTP Status: $HTTP_CODE"
    echo "Response: $BODY"
    exit 1
fi

echo ""
echo "=========================================="
