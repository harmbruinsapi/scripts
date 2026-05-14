#!/bin/bash
# Complete Server Reinstall Setup Script for synergytechhub
# Run this script after fresh Ubuntu installation with SSH key configured
# Usage: bash server-reinstall-complete.sh

set -e  # Exit on any error

echo "=================================================="
echo "SynergyTechHub Server Reinstall Setup"
echo "Server: 213.32.24.176"
echo "Date: $(date)"
echo "=================================================="

# Update system
echo ""
echo "[1/10] Updating system packages..."
sudo apt-get update
sudo apt-get upgrade -y

# Install essential packages
echo ""
echo "[2/10] Installing essential packages..."
sudo apt-get install -y \
    apt-transport-https \
    ca-certificates \
    curl \
    gnupg \
    lsb-release \
    git \
    ufw \
    fail2ban \
    postgresql \
    postgresql-contrib \
    nginx

# Install Docker
echo ""
echo "[3/10] Installing Docker..."
if ! command -v docker &> /dev/null; then
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /usr/share/keyrings/docker-archive-keyring.gpg
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/docker-archive-keyring.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
    sudo apt-get update
    sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin
    sudo usermod -aG docker ubuntu
    sudo systemctl enable docker
    sudo systemctl start docker
    echo "Docker installed successfully"
else
    echo "Docker already installed"
fi

# Install Docker Compose standalone
echo ""
echo "[4/10] Installing Docker Compose..."
if ! command -v docker-compose &> /dev/null; then
    sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
    sudo chmod +x /usr/local/bin/docker-compose
    docker-compose --version
    echo "Docker Compose installed successfully"
else
    echo "Docker Compose already installed"
fi

# Configure firewall
echo ""
echo "[5/10] Configuring firewall..."
sudo ufw --force enable
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow 22/tcp    # SSH
sudo ufw allow 80/tcp    # HTTP
sudo ufw allow 443/tcp   # HTTPS
sudo ufw allow 5432/tcp  # PostgreSQL (for local services)
sudo ufw status verbose

# Setup GitHub Actions runner directory
echo ""
echo "[6/10] Setting up GitHub Actions runner directory..."
sudo mkdir -p /home/ghrunner/actions-runner/_work/synergytechhub
sudo chown -R ubuntu:ubuntu /home/ghrunner

# Clone repository
echo ""
echo "[7/10] Cloning synergytechhub repository..."
cd /home/ghrunner/actions-runner/_work/synergytechhub
if [ ! -d "synergytechhub" ]; then
    git clone https://github.com/harmbruinsapi/synergytechhub.git
    cd synergytechhub
else
    cd synergytechhub
    git pull origin main
fi

# Create customer data directories
echo ""
echo "[8/10] Creating customer data directories..."
sudo mkdir -p /opt/synergy-customers
sudo mkdir -p /opt/synergy-customers-dev
sudo chown -R ubuntu:ubuntu /opt/synergy-customers
sudo chown -R ubuntu:ubuntu /opt/synergy-customers-dev

# Configure Nginx
echo ""
echo "[9/10] Configuring Nginx..."
# Copy nginx configs
sudo cp nginx-promotion.conf /etc/nginx/sites-available/promotion.synergytechhub.com 2>/dev/null || echo "nginx-promotion.conf not found, skipping"
sudo cp nginx-promotion-dev.conf /etc/nginx/sites-available/promotion-dev.synergytechhub.com 2>/dev/null || echo "nginx-promotion-dev.conf not found, skipping"

# Create symlinks
sudo ln -sf /etc/nginx/sites-available/promotion.synergytechhub.com /etc/nginx/sites-enabled/ 2>/dev/null || echo "Symlink for promotion already exists"
sudo ln -sf /etc/nginx/sites-available/promotion-dev.synergytechhub.com /etc/nginx/sites-enabled/ 2>/dev/null || echo "Symlink for promotion-dev already exists"

# Remove default site
sudo rm -f /etc/nginx/sites-enabled/default

# Test and reload nginx
sudo nginx -t
sudo systemctl enable nginx
sudo systemctl restart nginx

# Setup PostgreSQL
echo ""
echo "[10/10] Configuring PostgreSQL..."
sudo systemctl enable postgresql
sudo systemctl start postgresql

# Create PostgreSQL databases and users (add your specific DB setup here)
sudo -u postgres psql -c "CREATE USER synergy WITH PASSWORD 'your-secure-password-here';" 2>/dev/null || echo "User may already exist"
sudo -u postgres psql -c "CREATE DATABASE synergytechhub OWNER synergy;" 2>/dev/null || echo "Database may already exist"
sudo -u postgres psql -c "GRANT ALL PRIVILEGES ON DATABASE synergytechhub TO synergy;" 2>/dev/null || echo "Privileges already granted"

# Login to GitHub Container Registry
echo ""
echo "Logging into GitHub Container Registry..."
echo "You need to provide a GitHub Personal Access Token with packages:read permission"
echo "Token can be created at: https://github.com/settings/tokens"
read -sp "Enter GitHub PAT: " GITHUB_TOKEN
echo ""
echo "$GITHUB_TOKEN" | docker login ghcr.io -u harmbruinsapi --password-stdin

# Build and start Docker containers
echo ""
echo "Building and starting Docker containers..."
cd /home/ghrunner/actions-runner/_work/synergytechhub/synergytechhub/Project

# Start production containers
echo "Starting PRODUCTION containers..."
docker-compose up -d promotion-website provisioning-service

# Start development containers
echo "Starting DEVELOPMENT containers..."
docker-compose up -d promotion-website-dev provisioning-service-dev

# Show container status
echo ""
echo "Container status:"
docker ps

# Setup systemd service to start containers on boot
echo ""
echo "Creating systemd service for auto-start on boot..."
sudo tee /etc/systemd/system/synergytechhub-containers.service > /dev/null <<EOF
[Unit]
Description=SynergyTechHub Docker Containers
Requires=docker.service
After=docker.service

[Service]
Type=oneshot
RemainAfterExit=yes
WorkingDirectory=/home/ghrunner/actions-runner/_work/synergytechhub/synergytechhub/Project
ExecStart=/usr/local/bin/docker-compose up -d
ExecStop=/usr/local/bin/docker-compose down
User=ubuntu
Group=ubuntu

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable synergytechhub-containers.service

echo ""
echo "=================================================="
echo "✅ Server setup completed successfully!"
echo "=================================================="
echo ""
echo "Services Status:"
echo "- Docker: $(systemctl is-active docker)"
echo "- Nginx: $(systemctl is-active nginx)"
echo "- PostgreSQL: $(systemctl is-active postgresql)"
echo "- Containers: $(docker ps --format 'table {{.Names}}\t{{.Status}}' | tail -n +2 | wc -l) running"
echo ""
echo "URLs to test:"
echo "- Production: https://promotion.synergytechhub.com"
echo "- Development: https://promotion-dev.synergytechhub.com"
echo ""
echo "Next steps:"
echo "1. Test SSH connection: ssh ubuntu@213.32.24.176"
echo "2. Setup GitHub Actions self-hosted runner"
echo "3. Configure DNS if not already done"
echo "4. Setup SSL certificates (Cloudflare origin certificates or Let's Encrypt)"
echo "5. Configure environment variables in .env files"
echo "6. Update PostgreSQL password in the script above"
echo ""
echo "Logs locations:"
echo "- Docker logs: docker logs <container-name>"
echo "- Nginx logs: /var/log/nginx/"
echo "- System logs: journalctl -xe"
echo "=================================================="
