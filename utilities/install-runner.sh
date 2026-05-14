#!/bin/bash
# Quick script to install/reinstall GitHub Actions runner on the server
# Run this on the server as ubuntu user: bash install-runner.sh <GITHUB_TOKEN>

set -e

if [ -z "$1" ]; then
    echo "Usage: $0 <GITHUB_RUNNER_TOKEN>"
    echo ""
    echo "Get token from: https://github.com/harmbruinsapi/synergytechhub/settings/actions/runners/new"
    exit 1
fi

RUNNER_TOKEN="$1"
RUNNER_VERSION="2.311.0"
GITHUB_REPO="harmbruinsapi/synergytechhub"

echo "=========================================="
echo "🚀 Installing GitHub Actions Runner"
echo "=========================================="

# Switch to ghrunner user and install
sudo -u ghrunner bash << EOFGHRUNNER
set -e
cd /home/ghrunner

echo "📥 Downloading GitHub Actions Runner..."

# Remove old installation if exists
if [ -d "actions-runner" ]; then
    echo "🗑️  Removing old installation..."
    cd actions-runner
    # Try to remove service first
    if [ -f "svc.sh" ]; then
        sudo ./svc.sh stop 2>/dev/null || true
        sudo ./svc.sh uninstall 2>/dev/null || true
    fi
    cd ..
    rm -rf actions-runner
fi

mkdir -p actions-runner
cd actions-runner

# Download runner
curl -o actions-runner-linux-x64-${RUNNER_VERSION}.tar.gz -L \
  https://github.com/actions/runner/releases/download/v${RUNNER_VERSION}/actions-runner-linux-x64-${RUNNER_VERSION}.tar.gz

# Extract
tar xzf ./actions-runner-linux-x64-${RUNNER_VERSION}.tar.gz
rm actions-runner-linux-x64-${RUNNER_VERSION}.tar.gz

echo "✅ Runner files extracted"

# Configure runner
echo ""
echo "🔧 Configuring runner..."
./config.sh --url https://github.com/${GITHUB_REPO} \
  --token ${RUNNER_TOKEN} \
  --name prod \
  --labels self-hosted,prod,docker \
  --work _work \
  --unattended \
  --replace

echo "✅ Runner configured"
EOFGHRUNNER

echo ""
echo "🔧 Installing runner as systemd service..."

# Install and start service
cd /home/ghrunner/actions-runner
sudo ./svc.sh install ghrunner
sudo ./svc.sh start

echo ""
echo "✅ Runner service installed and started"
echo ""

# Show status
sudo ./svc.sh status

echo ""
echo "=========================================="
echo "✅ Installation Complete!"
echo "=========================================="
echo ""
echo "Runner Details:"
echo "  Name: prod"
echo "  Labels: self-hosted, prod, docker"
echo "  Repository: ${GITHUB_REPO}"
echo ""
echo "Verify runner is online:"
echo "  https://github.com/${GITHUB_REPO}/settings/actions/runners"
echo ""
echo "Service Management:"
echo "  cd /home/ghrunner/actions-runner"
echo "  sudo ./svc.sh status   - Check status"
echo "  sudo ./svc.sh start    - Start service"
echo "  sudo ./svc.sh stop     - Stop service"
echo "  sudo ./svc.sh restart  - Restart service"
echo ""
