#!/bin/bash
# Post-Reinstall Setup Script for SynergyTechHub
# This script runs after fresh Ubuntu installation
# It fetches SSH keys from GitHub and sets up the complete server environment
# Usage: bash post-reinstall-setup.sh

set -e  # Exit on any error

GITHUB_USER="harmbruinsapi"
GITHUB_REPO="synergytechhub"
SERVER_USER="ubuntu"
SSH_KEY_FINGERPRINT="SHA256:zzr55BSyNmehImeYVRtMl/0nTh5Ia3GzNDBiEx5I8bk"

echo "=================================================="
echo "SynergyTechHub Post-Reinstall Setup"
echo "Server: $(hostname -I | awk '{print $1}')"
echo "User: $(whoami)"
echo "Date: $(date)"
echo "=================================================="

# Ensure we're running as the correct user
if [ "$(whoami)" != "$SERVER_USER" ] && [ "$(whoami)" != "root" ]; then
    echo "ERROR: This script should be run as user '$SERVER_USER' or 'root'"
    exit 1
fi

# Step 1: Add SSH key from GitHub (if not already present)
echo ""
echo "[1/12] Configuring SSH keys from GitHub..."
mkdir -p ~/.ssh
chmod 700 ~/.ssh

# Fetch SSH keys from GitHub
echo "Fetching SSH keys from GitHub user: $GITHUB_USER..."
curl -fsSL "https://github.com/$GITHUB_USER.keys" >> ~/.ssh/authorized_keys.tmp

# Remove duplicates and update authorized_keys
if [ -f ~/.ssh/authorized_keys ]; then
    cat ~/.ssh/authorized_keys >> ~/.ssh/authorized_keys.tmp
fi
sort -u ~/.ssh/authorized_keys.tmp > ~/.ssh/authorized_keys
rm -f ~/.ssh/authorized_keys.tmp
chmod 600 ~/.ssh/authorized_keys

echo "SSH keys configured. Authorized keys:"
cat ~/.ssh/authorized_keys

# Step 2: Update system
echo ""
echo "[2/12] Updating system packages..."
sudo apt-get update
sudo apt-get upgrade -y

# Step 3: Install essential packages
echo ""
echo "[3/12] Installing essential packages..."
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
    nginx \
    wget \
    software-properties-common

# Step 4: Install Docker
echo ""
echo "[4/12] Installing Docker..."
if ! command -v docker &> /dev/null; then
    # Add Docker's official GPG key
    sudo install -m 0755 -d /etc/apt/keyrings
    sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
    sudo chmod a+r /etc/apt/keyrings/docker.asc

    # Add the repository to Apt sources
    echo \
      "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu \
      $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
      sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
    
    sudo apt-get update
    sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
    
    # Add ubuntu user to docker group
    sudo usermod -aG docker $SERVER_USER
    
    sudo systemctl enable docker
    sudo systemctl start docker
    echo "✅ Docker installed successfully"
else
    echo "✅ Docker already installed"
fi

# Step 5: Install Docker Compose standalone
echo ""
echo "[5/12] Installing Docker Compose..."
if ! command -v docker-compose &> /dev/null; then
    DOCKER_COMPOSE_VERSION=$(curl -s https://api.github.com/repos/docker/compose/releases/latest | grep 'tag_name' | cut -d\" -f4)
    sudo curl -L "https://github.com/docker/compose/releases/download/${DOCKER_COMPOSE_VERSION}/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
    sudo chmod +x /usr/local/bin/docker-compose
    docker-compose --version
    echo "✅ Docker Compose installed successfully"
else
    echo "✅ Docker Compose already installed"
fi

# Step 6: Configure firewall
echo ""
echo "[6/12] Configuring firewall..."
sudo ufw --force enable
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow 22/tcp comment 'SSH'
sudo ufw allow 80/tcp comment 'HTTP'
sudo ufw allow 443/tcp comment 'HTTPS'
sudo ufw allow 5432/tcp comment 'PostgreSQL'
echo "✅ Firewall configured"
sudo ufw status verbose

# Step 7: Setup GitHub Actions runner directory structure
echo ""
echo "[7/12] Setting up directory structure..."
sudo mkdir -p /home/ghrunner/actions-runner/_work/$GITHUB_REPO
sudo chown -R $SERVER_USER:$SERVER_USER /home/ghrunner

# Step 8: Clone repository
echo ""
echo "[8/12] Cloning $GITHUB_REPO repository..."
cd /home/ghrunner/actions-runner/_work/$GITHUB_REPO
if [ ! -d "$GITHUB_REPO" ]; then
    git clone "https://github.com/$GITHUB_USER/$GITHUB_REPO.git"
    cd $GITHUB_REPO
    echo "✅ Repository cloned"
else
    cd $GITHUB_REPO
    git pull origin main
    echo "✅ Repository updated"
fi

REPO_PATH="/home/ghrunner/actions-runner/_work/$GITHUB_REPO/$GITHUB_REPO"
echo "Repository path: $REPO_PATH"

# Step 9: Create customer data directories
echo ""
echo "[9/12] Creating customer data directories..."
sudo mkdir -p /opt/synergy-customers
sudo mkdir -p /opt/synergy-customers-dev
sudo chown -R $SERVER_USER:$SERVER_USER /opt/synergy-customers
sudo chown -R $SERVER_USER:$SERVER_USER /opt/synergy-customers-dev
echo "✅ Customer directories created"

# Step 10: Configure Nginx
echo ""
echo "[10/12] Configuring Nginx..."

# Check if nginx config files exist in repo
if [ -f "$REPO_PATH/nginx-promotion.conf" ]; then
    sudo cp "$REPO_PATH/nginx-promotion.conf" /etc/nginx/sites-available/promotion.synergytechhub.com
    sudo ln -sf /etc/nginx/sites-available/promotion.synergytechhub.com /etc/nginx/sites-enabled/
    echo "✅ Production nginx config installed"
else
    echo "⚠️  nginx-promotion.conf not found in repository"
fi

if [ -f "$REPO_PATH/nginx-promotion-dev.conf" ]; then
    sudo cp "$REPO_PATH/nginx-promotion-dev.conf" /etc/nginx/sites-available/promotion-dev.synergytechhub.com
    sudo ln -sf /etc/nginx/sites-available/promotion-dev.synergytechhub.com /etc/nginx/sites-enabled/
    echo "✅ Development nginx config installed"
else
    echo "⚠️  nginx-promotion-dev.conf not found in repository"
fi

# Remove default site
sudo rm -f /etc/nginx/sites-enabled/default

# Test and reload nginx
if sudo nginx -t; then
    sudo systemctl enable nginx
    sudo systemctl restart nginx
    echo "✅ Nginx configured and restarted"
else
    echo "⚠️  Nginx configuration test failed"
fi

# Step 11: Setup PostgreSQL
echo ""
echo "[11/12] Configuring PostgreSQL..."
sudo systemctl enable postgresql
sudo systemctl start postgresql

# Create PostgreSQL user and database
echo "Creating PostgreSQL user and database..."
sudo -u postgres psql -c "CREATE USER synergy WITH PASSWORD 'ChangeThisPassword123!';" 2>/dev/null || echo "PostgreSQL user may already exist"
sudo -u postgres psql -c "CREATE DATABASE synergytechhub OWNER synergy;" 2>/dev/null || echo "PostgreSQL database may already exist"
sudo -u postgres psql -c "GRANT ALL PRIVILEGES ON DATABASE synergytechhub TO synergy;" 2>/dev/null || echo "PostgreSQL privileges already granted"

echo "✅ PostgreSQL configured"
echo "⚠️  IMPORTANT: Change PostgreSQL password with: sudo -u postgres psql -c \"ALTER USER synergy WITH PASSWORD 'your-secure-password';\""

# Step 12: Setup Docker containers
echo ""
echo "[12/12] Setting up Docker containers..."

# Create GitHub token prompt
echo ""
echo "=================================================="
echo "GitHub Container Registry Login Required"
echo "=================================================="
echo ""
echo "To pull Docker images from ghcr.io, you need a GitHub Personal Access Token."
echo ""
echo "To create a token:"
echo "1. Go to: https://github.com/settings/tokens/new"
echo "2. Note: 'synergytechhub-server-access'"
echo "3. Select scope: 'read:packages'"
echo "4. Click 'Generate token'"
echo "5. Copy the token"
echo ""
read -sp "Enter GitHub Personal Access Token (or press Enter to skip): " GITHUB_TOKEN
echo ""

if [ -n "$GITHUB_TOKEN" ]; then
    echo "$GITHUB_TOKEN" | docker login ghcr.io -u $GITHUB_USER --password-stdin
    echo "✅ Logged into GitHub Container Registry"
    
    # Pull and start containers
    cd "$REPO_PATH/Project"
    
    echo ""
    echo "Starting Docker containers..."
    docker-compose pull
    docker-compose up -d
    
    echo ""
    echo "Container status:"
    docker ps --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}'
    
    # Create systemd service for auto-start
    echo ""
    echo "Creating systemd service for auto-start..."
    sudo tee /etc/systemd/system/synergytechhub-containers.service > /dev/null <<EOF
[Unit]
Description=SynergyTechHub Docker Containers
Requires=docker.service
After=docker.service network-online.target
Wants=network-online.target

[Service]
Type=oneshot
RemainAfterExit=yes
WorkingDirectory=$REPO_PATH/Project
ExecStart=/usr/local/bin/docker-compose up -d
ExecStop=/usr/local/bin/docker-compose down
User=$SERVER_USER
Group=$SERVER_USER
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF

    sudo systemctl daemon-reload
    sudo systemctl enable synergytechhub-containers.service
    echo "✅ Systemd service created and enabled"
else
    echo "⚠️  Skipped GitHub Container Registry login"
    echo "   You can login later with: echo 'YOUR_TOKEN' | docker login ghcr.io -u $GITHUB_USER --password-stdin"
    echo "   Then run: cd $REPO_PATH/Project && docker-compose up -d"
fi

# Final summary
echo ""
echo "=================================================="
echo "✅ Server Setup Completed!"
echo "=================================================="
echo ""
echo "📋 Configuration Summary:"
echo "├─ Server User: $SERVER_USER"
echo "├─ Repository: $REPO_PATH"
echo "├─ Customer Data: /opt/synergy-customers (prod), /opt/synergy-customers-dev (dev)"
echo "├─ Docker: $(docker --version)"
echo "├─ Docker Compose: $(docker-compose --version)"
echo "├─ Nginx: $(nginx -v 2>&1)"
echo "└─ PostgreSQL: $(sudo -u postgres psql --version)"
echo ""
echo "🔐 SSH Keys:"
echo "├─ Authorized keys configured from GitHub"
echo "└─ SSH config: ~/.ssh/authorized_keys"
echo ""
echo "🐳 Docker Containers:"
if [ -n "$GITHUB_TOKEN" ]; then
    docker ps --format '├─ {{.Names}}: {{.Status}}'
    echo "└─ Auto-start service: enabled"
else
    echo "└─ Not started (GitHub token not provided)"
fi
echo ""
echo "🌐 Services Status:"
echo "├─ Docker: $(systemctl is-active docker)"
echo "├─ Nginx: $(systemctl is-active nginx)"
echo "└─ PostgreSQL: $(systemctl is-active postgresql)"
echo ""
echo "🔗 URLs to Test:"
echo "├─ Production: https://promotion.synergytechhub.com"
echo "└─ Development: https://promotion-dev.synergytechhub.com"
echo ""
echo "📝 Next Steps:"
echo "1. Change PostgreSQL password:"
echo "   sudo -u postgres psql -c \"ALTER USER synergy WITH PASSWORD 'your-secure-password';\""
echo ""
echo "2. Setup GitHub Actions self-hosted runner:"
echo "   mkdir -p ~/actions-runner && cd ~/actions-runner"
echo "   curl -o actions-runner-linux-x64.tar.gz -L https://github.com/actions/runner/releases/latest/download/actions-runner-linux-x64-2.311.0.tar.gz"
echo "   tar xzf ./actions-runner-linux-x64.tar.gz"
echo "   ./config.sh --url https://github.com/$GITHUB_USER/$GITHUB_REPO --token YOUR_RUNNER_TOKEN --labels prod,docker"
echo "   sudo ./svc.sh install && sudo ./svc.sh start"
echo ""
echo "3. Configure environment variables:"
echo "   cd $REPO_PATH/Project"
echo "   nano .env  # Edit database passwords, API keys, etc."
echo ""
echo "4. Test services:"
echo "   curl http://localhost:3200  # Production frontend"
echo "   curl http://localhost:3201  # Dev frontend"
echo "   docker logs promotion-website"
echo ""
echo "5. If you skipped GitHub token, login and start containers:"
echo "   echo 'YOUR_TOKEN' | docker login ghcr.io -u $GITHUB_USER --password-stdin"
echo "   cd $REPO_PATH/Project"
echo "   docker-compose up -d"
echo ""
echo "📚 Documentation:"
echo "├─ Reinstall Checklist: $REPO_PATH/SERVER_REINSTALL_CHECKLIST_COMPLETE.md"
echo "└─ Logs: journalctl -xe, docker logs <container>, /var/log/nginx/"
echo ""
echo "=================================================="
echo "🎉 Setup complete! Server is ready for deployment."
echo "=================================================="
