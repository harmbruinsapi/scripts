#!/bin/bash

# Workflow Assignment Helper Script
# Usage: ./assign-workflow-to-user.sh [user_id] [workflow_type]
# Example: ./assign-workflow-to-user.sh 5 cargo
# Example: ./assign-workflow-to-user.sh 5 null  (removes workflow, full platform access)

set -e

# Configuration
BACKEND_URL="${BACKEND_URL:-http://localhost:8080}"
ADMIN_TOKEN="${ADMIN_TOKEN}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Help message
show_help() {
  echo -e "${GREEN}Workflow Assignment Helper${NC}"
  echo ""
  echo "Usage: $0 [user_id] [workflow_type]"
  echo ""
  echo "Workflow Types:"
  echo "  - cargo      : Cargo documentation workflow (for truck drivers)"
  echo "  - invoice    : Invoice processing workflow (future)"
  echo "  - inspection : Quality inspection workflow (future)"
  echo "  - null       : Remove workflow assignment (full platform access)"
  echo ""
  echo "Examples:"
  echo "  $0 5 cargo      # Assign user ID 5 to cargo workflow"
  echo "  $0 5 null       # Give user ID 5 full platform access"
  echo ""
  echo "Environment Variables:"
  echo "  BACKEND_URL  : Backend API URL (default: http://localhost:8080)"
  echo "  ADMIN_TOKEN  : Admin JWT token (required)"
  echo ""
  exit 0
}

# Check if help requested
if [ "$1" = "-h" ] || [ "$1" = "--help" ]; then
  show_help
fi

# Check arguments
if [ $# -ne 2 ]; then
  echo -e "${RED}Error: Incorrect number of arguments${NC}"
  show_help
fi

USER_ID=$1
WORKFLOW_TYPE=$2

# Check if admin token is set
if [ -z "$ADMIN_TOKEN" ]; then
  echo -e "${RED}Error: ADMIN_TOKEN environment variable not set${NC}"
  echo ""
  echo "Please set your admin token:"
  echo "  export ADMIN_TOKEN='your-admin-jwt-token-here'"
  echo ""
  echo "You can get your token from:"
  echo "  1. Login to the admin dashboard"
  echo "  2. Open browser DevTools → Console"
  echo "  3. Run: localStorage.getItem('authToken')"
  echo ""
  exit 1
fi

# Convert "null" string to actual null JSON value
if [ "$WORKFLOW_TYPE" = "null" ]; then
  WORKFLOW_JSON="null"
else
  WORKFLOW_JSON="\"$WORKFLOW_TYPE\""
fi

# Make API request
echo -e "${YELLOW}Updating workflow type for user ID ${USER_ID}...${NC}"
echo ""

RESPONSE=$(curl -s -w "\n%{http_code}" -X PUT \
  "${BACKEND_URL}/api/v1/admin/auth/users/${USER_ID}/workflow-type" \
  -H "Authorization: Bearer ${ADMIN_TOKEN}" \
  -H "Content-Type: application/json" \
  -d "{\"workflowType\": ${WORKFLOW_JSON}}")

# Extract HTTP status code
HTTP_CODE=$(echo "$RESPONSE" | tail -n 1)
BODY=$(echo "$RESPONSE" | sed '$d')

# Check response
if [ "$HTTP_CODE" = "200" ]; then
  echo -e "${GREEN}✅ Success!${NC}"
  echo ""
  echo "Response:"
  echo "$BODY" | jq '.' 2>/dev/null || echo "$BODY"
  echo ""
  
  if [ "$WORKFLOW_TYPE" = "null" ]; then
    echo -e "${GREEN}User now has full platform access${NC}"
    echo "When they login, they will be redirected to /dashboard"
  else
    echo -e "${GREEN}User assigned to '$WORKFLOW_TYPE' workflow${NC}"
    echo "When they login, they will be redirected to /workflow"
    echo "They will ONLY see the $WORKFLOW_TYPE interface (no navigation, documents, etc.)"
  fi
  echo ""
  echo -e "${YELLOW}⚠️  User must logout and login again for changes to take effect${NC}"
  echo ""
else
  echo -e "${RED}❌ Failed (HTTP $HTTP_CODE)${NC}"
  echo ""
  echo "Response:"
  echo "$BODY"
  echo ""
  exit 1
fi
