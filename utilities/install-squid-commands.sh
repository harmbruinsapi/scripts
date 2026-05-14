#!/bin/bash
# ⚠️ DEPRECATED - Squid Installation Script

echo "⚠️  This script is DEPRECATED"
echo "Squid has been completely removed from the infrastructure"
echo ""
echo "The system now uses a direct nginx proxy (port 8888)"
echo "with embedded Bearer token authentication"
echo ""
echo "See: docs/development/INSTALL_SQUID.md for migration details"
exit 0

dns_nameservers 8.8.8.8 8.8.4.4

# Performance tuning
forwarded_for delete
via off
request_header_access X-Forwarded-For deny all
EOF

# 5. Set permissions
sudo chown root:root /etc/squid/squid.conf
sudo chmod 644 /etc/squid/squid.conf

# 6. Initialize Squid cache directories
sudo squid -z

# 7. Start Squid service
sudo systemctl restart squid

# 8. Enable Squid on boot
sudo systemctl enable squid

echo ""
echo "=== Installation Complete! ==="
echo ""

# 9. Verify Squid is running
echo "=== Verification ==="
sudo systemctl status squid --no-pager
echo ""
ss -tlnp | grep 3128
echo ""

# 10. Test from host
echo "=== Testing proxy from host ==="
curl -v -x http://127.0.0.1:3128 https://qwen-2-5-vl-72b-instruct.endpoints.kepler.ai.cloud.ovh.net 2>&1 | head -20

echo ""
echo "=== Next Steps ==="
echo "1. If test above shows 'Connected', proxy is working!"
echo "2. Restart backend container: docker compose restart backend"
echo "3. Monitor Squid logs: sudo tail -f /var/log/squid/access.log"
echo "4. Test AI features in frontend"
