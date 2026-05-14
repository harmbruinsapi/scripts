#!/bin/bash

#################################################################
# SynergyTechHub Server Post-Reinstall Setup Script
# Run this after a fresh Ubuntu installation on 213.32.24.176
#################################################################

set -e  # Exit on any error

echo "=========================================="
echo "🚀 SynergyTechHub Server Setup"
echo "=========================================="
echo ""
echo "This script will install and configure:"
echo "  - Docker & Docker Compose"
echo "  - Nginx"
echo "  - GitHub Actions Runner"
echo "  - PostgreSQL"
echo "  - All required dependencies"
echo ""
read -p "Press Enter to continue or Ctrl+C to cancel..."

#################################################################
# 1. System Update
#################################################################
echo ""
echo "📦 Updating system packages..."
sudo apt update
sudo apt upgrade -y

#################################################################
# 2. Install Basic Tools
#################################################################
echo ""
echo "🔧 Installing basic tools..."
sudo apt install -y \
    curl \
    wget \
    git \
    build-essential \
    software-properties-common \
    apt-transport-https \
    ca-certificates \
    gnupg \
    lsb-release \
    ufw \
    htop \
    vim \
    nano \
    net-tools \
    jq

#################################################################
# 3. Install Docker
#################################################################
echo ""
echo "🐳 Installing Docker..."

# Remove old Docker versions
sudo apt remove -y docker docker-engine docker.io containerd runc || true

# Add Docker's official GPG key
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /usr/share/keyrings/docker-archive-keyring.gpg

# Add Docker repository
echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/docker-archive-keyring.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

# Install Docker
sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# Add ubuntu user to docker group
sudo usermod -aG docker ubuntu

# Enable Docker service
sudo systemctl enable docker
sudo systemctl start docker

echo "✅ Docker installed: $(docker --version)"

#################################################################
# 4. Install Nginx
#################################################################
echo ""
echo "🌐 Installing Nginx..."
sudo apt install -y nginx

# Enable Nginx
sudo systemctl enable nginx
sudo systemctl start nginx

echo "✅ Nginx installed: $(nginx -v 2>&1)"

#################################################################
# 5. Install PostgreSQL
#################################################################
echo ""
echo "🐘 Installing PostgreSQL..."
sudo apt install -y postgresql postgresql-contrib

# Enable PostgreSQL
sudo systemctl enable postgresql
sudo systemctl start postgresql

echo "✅ PostgreSQL installed: $(psql --version)"

#################################################################
# 6. Configure Firewall (UFW)
#################################################################
echo ""
echo "🔥 Configuring firewall..."
sudo ufw --force enable
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow ssh
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp
sudo ufw allow 5432/tcp  # PostgreSQL (if needed externally)

echo "✅ Firewall configured"

#################################################################
# 7. Create Directory Structure
#################################################################
echo ""
echo "📁 Creating directory structure..."

# Customer directories
sudo mkdir -p /opt/synergy-customers
sudo mkdir -p /opt/synergy-customers-dev
sudo chown -R ubuntu:ubuntu /opt/synergy-customers
sudo chown -R ubuntu:ubuntu /opt/synergy-customers-dev
sudo chmod -R 755 /opt/synergy-customers
sudo chmod -R 755 /opt/synergy-customers-dev

# GitHub Runner directory
mkdir -p /home/ubuntu/actions-runner

echo "✅ Directories created"

#################################################################
# 8. Clone Repository
#################################################################
echo ""
echo "📥 Cloning repository..."

# Create runner work directory structure
mkdir -p /home/ghrunner/actions-runner/_work/synergytechhub
cd /home/ghrunner/actions-runner/_work/synergytechhub

# Clone repository
if [ ! -d "synergytechhub" ]; then
    git clone https://github.com/harmbruinsapi/synergytechhub.git
else
    cd synergytechhub
    git pull origin main
    cd ..
fi

# Set ownership
sudo chown -R ubuntu:ubuntu /home/ghrunner

echo "✅ Repository cloned"

#################################################################
# 9. Setup Nginx Configurations
#################################################################
echo ""
echo "🔧 Setting up Nginx configurations..."

cd /home/ghrunner/actions-runner/_work/synergytechhub/synergytechhub

# Copy nginx configs if they exist
if [ -f "nginx-synergytechhub.conf" ]; then
    sudo cp nginx-synergytechhub.conf /etc/nginx/sites-available/synergytechhub.com
    sudo ln -sf /etc/nginx/sites-available/synergytechhub.com /etc/nginx/sites-enabled/
fi

if [ -f "nginx-promotion-dev.conf" ]; then
    sudo cp nginx-promotion-dev.conf /etc/nginx/sites-available/promotion-dev.synergytechhub.com
    sudo ln -sf /etc/nginx/sites-available/promotion-dev.synergytechhub.com /etc/nginx/sites-enabled/
fi

# Remove default nginx site
sudo rm -f /etc/nginx/sites-enabled/default

# Test and reload nginx
sudo nginx -t
sudo systemctl reload nginx

echo "✅ Nginx configured"

#################################################################
# 10. Install GitHub Actions Runner
#################################################################
echo ""
echo "🏃 Setting up GitHub Actions Runner..."
echo ""
echo "⚠️  MANUAL STEP REQUIRED:"
echo "   1. Go to: https://github.com/harmbruinsapi/synergytechhub/settings/actions/runners/new"
echo "   2. Follow the instructions to download and configure the runner"
echo "   3. Run the runner with: ./run.sh"
echo ""
echo "   Runner directory: /home/ubuntu/actions-runner"
echo ""
read -p "Press Enter when runner is set up..."

#################################################################
# 11. Build Docker Images
#################################################################
echo ""
echo "🐳 Building Docker images..."

cd /home/ghrunner/actions-runner/_work/synergytechhub/synergytechhub/Project

# Build images
docker compose build

echo "✅ Docker images built"

#################################################################
# 12. Start Services
#################################################################
echo ""
echo "🚀 Starting services..."

# Start production services
docker compose up -d backend frontend promotion-website provisioning-service

# Wait for services to start
sleep 20

# Show running containers
docker compose ps

echo "✅ Services started"

#################################################################
# 13. Setup Systemd Service for Docker Compose
#################################################################
echo ""
echo "⚙️  Creating systemd service for Docker Compose..."

sudo tee /etc/systemd/system/synergytechhub.service > /dev/null <<EOF
[Unit]
Description=SynergyTechHub Docker Compose Services
Requires=docker.service
After=docker.service

[Service]
Type=oneshot
RemainAfterExit=yes
WorkingDirectory=/home/ghrunner/actions-runner/_work/synergytechhub/synergytechhub/Project
ExecStart=/usr/bin/docker compose up -d
ExecStop=/usr/bin/docker compose down
TimeoutStartSec=0
User=ubuntu

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable synergytechhub.service

echo "✅ Systemd service created"

#################################################################
# 14. Summary
#################################################################
echo ""
echo "=========================================="
echo "✅ SERVER SETUP COMPLETE!"
echo "=========================================="
echo ""
echo "📋 Installed Services:"
echo "  ✅ Docker $(docker --version | cut -d' ' -f3)"
echo "  ✅ Nginx $(nginx -v 2>&1 | cut -d'/' -f2)"
echo "  ✅ PostgreSQL $(psql --version | cut -d' ' -f3)"
echo ""
echo "🌐 Configured Sites:"
echo "  • https://synergytechhub.com"
echo "  • https://promotion-dev.synergytechhub.com"
echo ""
echo "🐳 Docker Containers:"
docker compose -f /home/ghrunner/actions-runner/_work/synergytechhub/synergytechhub/Project/docker-compose.yml ps
echo ""
echo "📁 Directories:"
echo "  • /opt/synergy-customers (production)"
echo "  • /opt/synergy-customers-dev (development)"
echo "  • /home/ghrunner/actions-runner/_work/synergytechhub/synergytechhub (repository)"
echo ""
echo "🔧 Next Steps:"
echo "  1. Configure GitHub Actions runner (if not done)"
echo "  2. Set up PostgreSQL databases"
echo "  3. Configure environment variables in docker-compose.yml"
echo "  4. Test: https://synergytechhub.com"
echo "  5. Test: https://promotion-dev.synergytechhub.com"
echo ""
echo "🔄 To restart services: sudo systemctl restart synergytechhub"
echo "📊 To view logs: docker compose -f /home/ghrunner/actions-runner/_work/synergytechhub/synergytechhub/Project/docker-compose.yml logs -f"
echo ""
echo "=========================================="
