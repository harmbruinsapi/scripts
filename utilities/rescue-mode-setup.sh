#!/bin/bash
# Rescue Mode - Complete Setup Script
# Copy and paste this entire script into the console

set -e
echo "=========================================="
echo "🔧 Starting Server Rescue Mode Setup"
echo "=========================================="

# 1. Mount the server filesystem
echo ""
echo "📁 Step 1: Mounting filesystem..."
mkdir -p /mnt/server
mount /dev/sda2 /mnt/server || mount /dev/nvme0n1p2 /mnt/server
mount --bind /dev /mnt/server/dev
mount --bind /proc /mnt/server/proc
mount --bind /sys /mnt/server/sys
echo "✅ Filesystem mounted"

# 2. Chroot and add SSH key
echo ""
echo "🔑 Step 2: Adding SSH key..."
chroot /mnt/server /bin/bash <<'CHROOT_EOF'
mkdir -p /home/ubuntu/.ssh
chmod 700 /home/ubuntu/.ssh
echo "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMljbyK2d7ivegwqhq4+EkObr2w1oALO1JlhTAUz1L7h synergytechhub-server-key" >> /home/ubuntu/.ssh/authorized_keys
chmod 600 /home/ubuntu/.ssh/authorized_keys
chown -R ubuntu:ubuntu /home/ubuntu/.ssh
echo "✅ SSH key added"

# 3. Setup Nginx
echo ""
echo "🌐 Step 3: Setting up Nginx..."
cd /home/ghrunner/actions-runner/_work/synergytechhub/synergytechhub
git pull origin main || echo "Git pull skipped (might be offline)"
cp nginx-promotion-dev.conf /etc/nginx/sites-available/promotion-dev.synergytechhub.com
ln -sf /etc/nginx/sites-available/promotion-dev.synergytechhub.com /etc/nginx/sites-enabled/
nginx -t
echo "✅ Nginx configured"

# 4. Create directories
echo ""
echo "📂 Step 4: Creating directories..."
mkdir -p /opt/synergy-customers-dev
chown ubuntu:ubuntu /opt/synergy-customers-dev
chmod 755 /opt/synergy-customers-dev
echo "✅ Directories created"

echo ""
echo "=========================================="
echo "✅ SETUP COMPLETE!"
echo "=========================================="
CHROOT_EOF

# 5. Cleanup and exit
echo ""
echo "🧹 Cleaning up..."
umount /mnt/server/sys
umount /mnt/server/proc
umount /mnt/server/dev
umount /mnt/server
echo "✅ Unmounted"

echo ""
echo "=========================================="
echo "✅ ALL DONE!"
echo "=========================================="
echo ""
echo "Next steps:"
echo "1. Exit this terminal"
echo "2. Go to OVHcloud Manager"
echo "3. Change Netboot to 'Boot from hard disk'"
echo "4. Reboot the server"
echo "5. Wait 2-3 minutes"
echo "6. Test: ssh ubuntu@213.32.24.176"
echo ""
echo "After reboot, run: sudo systemctl reload nginx"
echo ""
