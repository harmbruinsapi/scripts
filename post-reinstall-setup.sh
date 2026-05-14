#!/bin/bash
set -e

echo "=== Post-Reinstall Server Setup ==="
echo "Starting at $(date)"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Ensure SSH stays accessible throughout
ensure_ssh_access() {
    echo -e "${GREEN}Ensuring SSH access is maintained...${NC}"
    sudo systemctl enable ssh
    sudo systemctl start ssh
    
    # Allow SSH immediately before any firewall changes
    sudo ufw allow 22/tcp comment 'SSH - CRITICAL DO NOT REMOVE'
    echo -e "${GREEN}✓ SSH port 22 is protected${NC}"
}

# Call this first, before anything else
ensure_ssh_access

# Update system
echo -e "${YELLOW}Updating system packages...${NC}"
sudo apt-get update
sudo apt-get upgrade -y

# Install essential packages
echo -e "${YELLOW}Installing essential packages...${NC}"
sudo apt-get install -y \
    curl \
    wget \
    git \
    software-properties-common \
    ca-certificates \
    gnupg \
    lsb-release \
    ufw \
    fail2ban

# Setup firewall with SSH protection
echo -e "${YELLOW}Configuring firewall...${NC}"
sudo ufw --force enable
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow 22/tcp comment 'SSH - CRITICAL'
sudo ufw allow 80/tcp comment 'HTTP'
sudo ufw allow 443/tcp comment 'HTTPS'
sudo ufw allow 5432/tcp comment 'PostgreSQL'
echo -e "${GREEN}✓ Firewall configured with SSH protected${NC}"

# Install Docker
echo -e "${YELLOW}Installing Docker...${NC}"
if ! command -v docker &> /dev/null; then
    curl -fsSL https://get.docker.com -o get-docker.sh
    sudo sh get-docker.sh
    sudo usermod -aG docker $USER
    rm get-docker.sh
    echo -e "${GREEN}✓ Docker installed${NC}"
else
    echo -e "${GREEN}✓ Docker already installed${NC}"
fi

# Install Docker Compose
echo -e "${YELLOW}Installing Docker Compose...${NC}"
if ! command -v docker-compose &> /dev/null; then
    sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
    sudo chmod +x /usr/local/bin/docker-compose
    echo -e "${GREEN}✓ Docker Compose installed${NC}"
else
    echo -e "${GREEN}✓ Docker Compose already installed${NC}"
fi

# Install Nginx
echo -e "${YELLOW}Installing Nginx...${NC}"
if ! command -v nginx &> /dev/null; then
    sudo apt-get install -y nginx
    sudo systemctl enable nginx
    sudo systemctl start nginx
    echo -e "${GREEN}✓ Nginx installed${NC}"
else
    echo -e "${GREEN}✓ Nginx already installed${NC}"
fi

# Install Certbot for Let's Encrypt
echo -e "${YELLOW}Installing Certbot...${NC}"
if ! command -v certbot &> /dev/null; then
    sudo apt-get install -y certbot python3-certbot-nginx
    echo -e "${GREEN}✓ Certbot installed${NC}"
else
    echo -e "${GREEN}✓ Certbot already installed${NC}"
fi

# Install PostgreSQL
echo -e "${YELLOW}Installing PostgreSQL...${NC}"
if ! command -v psql &> /dev/null; then
    sudo apt-get install -y postgresql postgresql-contrib
    sudo systemctl enable postgresql
    sudo systemctl start postgresql
    echo -e "${GREEN}✓ PostgreSQL installed${NC}"
else
    echo -e "${GREEN}✓ PostgreSQL already installed${NC}"
fi

# Setup PostgreSQL database
echo -e "${YELLOW}Setting up PostgreSQL database...${NC}"
sudo -u postgres psql -tc "SELECT 1 FROM pg_database WHERE datname = 'synergytechhub'" | grep -q 1 || \
sudo -u postgres psql <<EOF
CREATE USER synergy WITH PASSWORD 'synergy123';
CREATE DATABASE synergytechhub OWNER synergy;
GRANT ALL PRIVILEGES ON DATABASE synergytechhub TO synergy;
EOF
echo -e "${GREEN}✓ PostgreSQL database configured${NC}"

# Setup fail2ban for SSH protection
echo -e "${YELLOW}Configuring fail2ban for SSH protection...${NC}"
sudo systemctl enable fail2ban
sudo systemctl start fail2ban
echo -e "${GREEN}✓ fail2ban configured${NC}"

# Create SSH recovery script
echo -e "${YELLOW}Creating SSH recovery mechanism...${NC}"
cat > /tmp/ssh-recovery.sh << 'RECOVERY_SCRIPT'
#!/bin/bash
# SSH Recovery Script - Run this if SSH is blocked
echo "=== SSH RECOVERY MODE ==="
sudo ufw allow 22/tcp
sudo ufw reload
sudo systemctl restart ssh
echo "SSH should now be accessible on port 22"
RECOVERY_SCRIPT

sudo mv /tmp/ssh-recovery.sh /usr/local/bin/ssh-recovery
sudo chmod +x /usr/local/bin/ssh-recovery
echo -e "${GREEN}✓ SSH recovery script created at /usr/local/bin/ssh-recovery${NC}"

# Create systemd service for SSH watchdog
echo -e "${YELLOW}Creating SSH watchdog service...${NC}"
sudo tee /etc/systemd/system/ssh-watchdog.service > /dev/null <<EOF
[Unit]
Description=SSH Port Watchdog
After=network.target

[Service]
Type=oneshot
ExecStart=/bin/bash -c 'ufw allow 22/tcp && systemctl restart ssh'
StandardOutput=journal

[Install]
WantedBy=multi-user.target
EOF

sudo tee /etc/systemd/system/ssh-watchdog.timer > /dev/null <<EOF
[Unit]
Description=SSH Port Watchdog Timer
Requires=ssh-watchdog.service

[Timer]
OnBootSec=1min
OnUnitActiveSec=5min

[Install]
WantedBy=timers.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable ssh-watchdog.timer
sudo systemctl start ssh-watchdog.timer
echo -e "${GREEN}✓ SSH watchdog service enabled (checks every 5 minutes)${NC}"

# Final SSH check
ensure_ssh_access

echo ""
echo -e "${GREEN}=== Setup Complete ===${NC}"
echo ""
echo "Summary:"
echo "✓ System updated"
echo "✓ Docker & Docker Compose installed"
echo "✓ Nginx installed"
echo "✓ Certbot installed"
echo "✓ PostgreSQL installed and configured"
echo "✓ Firewall configured (SSH, HTTP, HTTPS, PostgreSQL)"
echo "✓ SSH protection enabled (port 22 always allowed)"
echo "✓ SSH watchdog service running"
echo "✓ fail2ban enabled for SSH protection"
echo ""
echo "SSH Recovery: If SSH gets blocked, use OVH console and run:"
echo "  sudo /usr/local/bin/ssh-recovery"
echo ""
echo "Next steps:"
echo "1. Use GitHub Actions workflow to deploy application"
echo "2. Run: gh workflow run deploy-with-nginx.yml"
echo ""
echo "Completed at $(date)"
