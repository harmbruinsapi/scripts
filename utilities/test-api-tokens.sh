#!/bin/bash
# Quick Test Script for API Token Authentication

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

echo -e "${YELLOW}========================================${NC}"
echo -e "${YELLOW}API Token Authentication Test${NC}"
echo -e "${YELLOW}========================================${NC}"
echo ""

# Configuration
BASE_URL="http://localhost:8080"
API_TOKEN="bd65629b-1234-5678-9abc-def123458b74"  # Replace with your actual token

echo -e "${YELLOW}Step 1: Test with API Token (UUID)${NC}"
echo "Token: $API_TOKEN"
echo ""

response=$(curl -s -o /dev/null -w "%{http_code}" \
  -H "Authorization: Bearer $API_TOKEN" \
  "$BASE_URL/api/documents")

if [ "$response" = "200" ]; then
    echo -e "${GREEN}✓ API Token authentication successful!${NC}"
else
    echo -e "${RED}✗ API Token authentication failed (HTTP $response)${NC}"
fi
echo ""

echo -e "${YELLOW}Step 2: Test with JWT Token (Login)${NC}"
echo "Logging in..."
echo ""

jwt_response=$(curl -s -X POST "$BASE_URL/api/auth/login" \
  -H "Content-Type: application/json" \
  -d '{"username":"admin","password":"admin123"}')

jwt_token=$(echo $jwt_response | grep -o '"token":"[^"]*' | cut -d'"' -f4)

if [ ! -z "$jwt_token" ]; then
    echo -e "${GREEN}✓ Login successful!${NC}"
    echo "JWT Token: ${jwt_token:0:50}..."
    echo ""
    
    response=$(curl -s -o /dev/null -w "%{http_code}" \
      -H "Authorization: Bearer $jwt_token" \
      "$BASE_URL/api/documents")
    
    if [ "$response" = "200" ]; then
        echo -e "${GREEN}✓ JWT Token authentication successful!${NC}"
    else
        echo -e "${RED}✗ JWT Token authentication failed (HTTP $response)${NC}"
    fi
else
    echo -e "${RED}✗ Login failed${NC}"
fi

echo ""
echo -e "${YELLOW}========================================${NC}"
echo -e "${YELLOW}Test Complete${NC}"
echo -e "${YELLOW}========================================${NC}"
echo ""
echo "Remember:"
echo "- API Tokens (UUID) are for automation"
echo "- JWT Tokens are for user applications (more secure)"
echo ""
