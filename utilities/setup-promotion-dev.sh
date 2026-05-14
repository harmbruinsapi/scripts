#!/bin/bash
# Setup script for promotion-dev environment

set -e

echo "=========================================="
echo "🚀 Setting up Promotion Development Environment"
echo "=========================================="

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Check if running as root or with sudo
if [ "$EUID" -ne 0 ]; then 
    echo -e "${RED}❌ Please run with sudo${NC}"
    exit 1
fi

# 1. Copy nginx configuration
echo -e "\n${YELLOW}📋 Step 1: Installing nginx configuration...${NC}"
if [ -f "nginx-promotion-dev.conf" ]; then
    cp nginx-promotion-dev.conf /etc/nginx/sites-available/promotion-dev.synergytechhub.com
    ln -sf /etc/nginx/sites-available/promotion-dev.synergytechhub.com /etc/nginx/sites-enabled/
    echo -e "${GREEN}✅ Nginx config installed${NC}"
else
    echo -e "${RED}❌ nginx-promotion-dev.conf not found${NC}"
    exit 1
fi

# 2. Test nginx configuration
echo -e "\n${YELLOW}🧪 Step 2: Testing nginx configuration...${NC}"
nginx -t
if [ $? -eq 0 ]; then
    echo -e "${GREEN}✅ Nginx config is valid${NC}"
else
    echo -e "${RED}❌ Nginx config has errors${NC}"
    exit 1
fi

# 3. Reload nginx
echo -e "\n${YELLOW}🔄 Step 3: Reloading nginx...${NC}"
systemctl reload nginx
echo -e "${GREEN}✅ Nginx reloaded${NC}"

# 4. Create customer directory for dev
echo -e "\n${YELLOW}📁 Step 4: Creating customer directory...${NC}"
mkdir -p /opt/synergy-customers-dev
chown -R ubuntu:ubuntu /opt/synergy-customers-dev
echo -e "${GREEN}✅ Directory created: /opt/synergy-customers-dev${NC}"

# 5. Start development services
echo -e "\n${YELLOW}🐳 Step 5: Starting promotion development services...${NC}"
cd Project
docker compose up -d promotion-website-dev provisioning-service-dev
echo -e "${GREEN}✅ Services started${NC}"

# 6. Wait and check health
echo -e "\n${YELLOW}⏳ Step 6: Checking service health...${NC}"
sleep 5

if curl -sf http://localhost:3201 > /dev/null 2>&1; then
    echo -e "${GREEN}✅ Promotion website DEV is running on port 3201${NC}"
else
    echo -e "${RED}⚠️  Promotion website DEV may not be running${NC}"
    docker compose logs promotion-website-dev --tail=20
fi

if curl -sf http://localhost:3501/health > /dev/null 2>&1; then
    echo -e "${GREEN}✅ Provisioning service DEV is running on port 3501${NC}"
else
    echo -e "${RED}⚠️  Provisioning service DEV may not be running${NC}"
    docker compose logs provisioning-service-dev --tail=20
fi

# 7. Summary
echo -e "\n=========================================="
echo -e "${GREEN}🎉 Promotion Development Environment Ready!${NC}"
echo -e "=========================================="
echo -e "📍 Services:"
echo -e "   • Promotion Website DEV:    http://localhost:3201"
echo -e "   • Provisioning Service DEV: http://localhost:3501"
echo -e "\n📍 Public URLs (via Cloudflare):"
echo -e "   • https://promotion-dev.synergytechhub.com"
echo -e "\n📋 Useful commands:"
echo -e "   • View logs: ${YELLOW}docker compose logs -f promotion-website-dev${NC}"
echo -e "   • Restart:   ${YELLOW}docker compose restart promotion-website-dev${NC}"
echo -e "   • Stop:      ${YELLOW}docker compose stop promotion-website-dev provisioning-service-dev${NC}"
echo -e "=========================================="
