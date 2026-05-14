#!/bin/bash

echo "=== Setting up Cloudflare Origin SSL Certificate ==="

# Create SSL directory
sudo mkdir -p /etc/nginx/ssl
sudo chmod 700 /etc/nginx/ssl

# Save certificate
cat << 'EOF' | sudo tee /etc/nginx/ssl/synergytechhub.crt > /dev/null
-----BEGIN CERTIFICATE-----
MIIEFTCCAv2gAwIBAgIUAdfPhuybZU2BD51GLEy4aWqKpuYwDQYJKoZIhvcNAQEL
BQAwgagxCzAJBgNVBAYTAlVTMRMwEQYDVQQIEwpDYWxpZm9ybmlhMRYwFAYDVQQH
Ew1TYW4gRnJhbmNpc2NvMRkwFwYDVQQKExBDbG91ZGZsYXJlLCBJbmMuMRswGQYD
VQQLExJ3d3cuY2xvdWRmbGFyZS5jb20xNDAyBgNVBAMTK01hbmFnZWQgQ0EgZGE0
MmI3ZTAyODY0ZTM5OGUwMGFiZGY2NWMwMjc3NjAwHhcNMjUxMTI4MjE1MjAwWhcN
NDAxMTI0MjE1MjAwWjAiMQswCQYDVQQGEwJVUzETMBEGA1UEAxMKQ2xvdWRmbGFy
ZTCCASIwDQYJKoZIhvcNAQEBBQADggEPADCCAQoCggEBAK7XumkmNKI0r0n1QGP0
hxmDBvd4KlaVDqpkE47xnyuP47kYH53/iT0hCpajRHzJi9xw/FfTGWP0omtM3+Tz
N3tCaN2E/oEUtmO7sOXgwdtyGEjTgJzdXUSwH1rfk0s0wWiKO5z5XUwrhsnrTJvf
21bYdVmCLJJUtCtGLL7hoKYbpLMAXtYEXHNkLZPh/8Gj2ZNnFyONAhTiQMT1hksp
TQpNuMKXhv66fkmn3NmgJoZBTAC3v/3LSjSqaPRsSG4efTCmrVX/knHaSCG2TnwX
cDJbYVWr65F+huIt4zbor8AYRdtyHphYwE56vAvAK6Jhm6x+E6XYSSWE9JJu13MI
2FUCAwEAAaOBuzCBuDATBgNVHSUEDDAKBggrBgEFBQcDAjAMBgNVHRMBAf8EAjAA
MB0GA1UdDgQWBBT6ykXQhyfhnfSUL/OO/50mBv0WEDAfBgNVHSMEGDAWgBRy/9lp
U5nSpeYfDDFKEM7ToiWo0DBTBgNVHR8ETDBKMEigRqBEhkJodHRwOi8vY3JsLmNs
b3VkZmxhcmUuY29tLzI1NTE3NjEwLWFhODUtNDEzMi05N2Y5LTY3MWIwNjAyZTk5
Ny5jcmwwDQYJKoZIhvcNAQELBQADggEBAF7TxFV1n5BJOoTmBap7X4DfmIoqJW4U
bVXjhRGroRw3xH8ARM52wvjP5dbl4hZFnUUWwBO7bZaVN/JHfuNVwgWhra3XNx/m
vMVfsk1uMSp1HS55HDcEVA3/SKyyuTWBoQn6Onth3RNwpH/lqVyFAXFPwL/11/jU
sp7a2+Me+6PudwjkGRLFXmJMVqs6UKcbYImBxJi5zKowrW4aw/zzgWrdyN/XQuB9
Q9qToSZba7qMrM5hrp+hBE68T4Jn+FcqCMvYd77Q75jGl2K9Zgck11enEcFqC6bt
FW5putYLkg7/kuG82BdUr+d/bjZrumTiTItOYf98N+J5ZuqC7OwRH+M=
-----END CERTIFICATE-----
EOF

echo "✅ Certificate saved to /etc/nginx/ssl/synergytechhub.crt"

# Save private key
cat << 'EOF' | sudo tee /etc/nginx/ssl/synergytechhub.key > /dev/null
-----BEGIN PRIVATE KEY-----
MIIEvgIBADANBgkqhkiG9w0BAQEFAASCBKgwggSkAgEAAoIBAQCu17ppJjSiNK9J
9UBj9IcZgwb3eCpWlQ6qZBOO8Z8rj+O5GB+d/4k9IQqWo0R8yYvccPxX0xlj9KJr
TN/k8zd7QmjdhP6BFLZju7Dl4MHbchhI04Cc3V1EsB9a35NLNMFoijuc+V1MK4bJ
60yb39tW2HVZgiySVLQrRiy+4aCmG6SzAF7WBFxzZC2T4f/Bo9mTZxcjjQIU4kDE
9YZLKU0KTbjCl4b+un5Jp9zZoCaGQUwAt7/9y0o0qmj0bEhuHn0wpq1V/5Jx2kgh
tk58F3AyW2FVq+uRfobiLeM26K/AGEXbch6YWMBOerwLwCuiYZusfhOl2EklhPSS
btdzCNhVAgMBAAECggEAEYOwu7nFCf6nFIyJz7l+ExMqDn4uF5BE8NKnlukjXbTD
RhZhjG09rS7zJZXjVXDHHuT+kjmmUHoADymbQA8RHrrPUGlzKTEO+DykAtMZ+Eac
oib1ukD+h9PwwCSnV6BIQ5WdVSMxsmCl1vJIMVEiYre6QaYlmt77UV5tOw3VDu6J
gIc26CZQLC+y7AdA5A00hJcirTE7Zcz6N3Oobhj957OQkQlnUje0SAKoiYLExnc5
OfTFPUMlq/FDTz7kxCZyXTN2RXLjNwOcvSGtD1u/A5ImyYE4PO6jRS5nn0y+1ygO
qoPS1i9cdQgGxhyyHXTVC9Sf4eulwIBtvShjEAHhAQKBgQDhAnPo6xgsNMzx+0QC
z6HtnCrKToCE3c6+wQrTGthh227OfzYC9c5j6/ZLSvjyZ+eE9IbQbl3iiryOevjS
g8v3HdF1/D43dDULASjKnbvLnjNXnb/KuGaAESMhe5sqvgZJEYoqKExfxobfGt99
9U9t6bwKmLM6U0oLJarYVqqqQQKBgQDG7HSeL1mEViYG7My+7pJ95EwzFTzRyxXY
zPprXr4Gkb4wKD3mUPHG2bzvBVdK1+Mq8eiryUfHFIsH9hvqx9e/mrxvqZI5V5zn
T1SJU5VhJQPgPdRt+Tr1PK4S+BTG37hOf8wPV/sdy77WgFwWcuSdBpUf64K8YXNT
5Xz6iHahFQKBgQCslE8GxNpjfZP7vXaqmUpfjrobNR7Jyb56/GErDZoNZFqWs2df
2dyVMzRTB4vtkNg4V7zXPO9xhGue9J7ICCJ2xT4UuoWVzuGoMRlyXozdXdePSgUC
nXCwpXRGiCG5JMp5XKSWNRZvFzv2/wuP9okXioCZuAkvoRZXemqRR9fagQKBgAKH
ROAx1+Bvu+IApoWSwLfq6/EGRxSfkTKFQHWW6bFprtIr4MWJp9kQMW+UUMy5u8By
/LMaRthH8ZBzV11/lsVvsQ92R06FR5BFGNz5+/8VGlyCTK3tKgut7sR89L6mX1BY
HX7gbmetjEprrT/3y+IXEFQsiSfd0Tpyw0jn7SIVAoGBAKdelXz0vApBTb36KT4D
SW04LgOyICF0/4fDC6IdjcKsXYc/pXGGhqzHQBwjy5G+IYPPIL7jI6Pl2kbG5o2x
TrJqToq/c2s04H5pLnYAvZP6+vtbQI5vEdH4H4Uq5FECxcC3X1VaXaxaVHWZvOKM
0ot/V+0Zx+ICXOlwJMurKLQk
-----END PRIVATE KEY-----
EOF

sudo chmod 600 /etc/nginx/ssl/synergytechhub.key
echo "✅ Private key saved to /etc/nginx/ssl/synergytechhub.key"

# Verify certificate expiration
EXPIRES=$(openssl x509 -in /etc/nginx/ssl/synergytechhub.crt -noout -enddate 2>/dev/null | cut -d= -f2)
echo ""
echo "📋 Certificate expires: $EXPIRES (15 years - no renewal needed)"

# Create nginx SSL configuration
echo ""
echo "📝 Creating nginx SSL configuration..."

sudo tee /etc/nginx/sites-available/synergytechhub-ssl.conf > /dev/null << 'NGINXEOF'
# HTTP to HTTPS redirect
server {
    listen 80;
    listen [::]:80;
    server_name synergytechhub.com *.synergytechhub.com;
    
    return 301 https://$host$request_uri;
}

# HTTPS configuration
server {
    listen 443 ssl http2;
    listen [::]:443 ssl http2;
    server_name synergytechhub.com *.synergytechhub.com;

    # Cloudflare Origin Certificate
    ssl_certificate /etc/nginx/ssl/synergytechhub.crt;
    ssl_certificate_key /etc/nginx/ssl/synergytechhub.key;

    # SSL configuration
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers HIGH:!aNULL:!MD5;
    ssl_prefer_server_ciphers on;

    # Security headers
    add_header Strict-Transport-Security "max-age=31536000; includeSubDomains" always;
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;

    # Proxy to Docker services (adjust ports as needed)
    location / {
        proxy_pass http://localhost:3000;  # Adjust to your frontend port
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_cache_bypass $http_upgrade;
    }

    # Backend API
    location /api/ {
        proxy_pass http://localhost:8080;  # Adjust to your backend port
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
NGINXEOF

echo "✅ Nginx configuration created"

# Enable the site
sudo ln -sf /etc/nginx/sites-available/synergytechhub-ssl.conf /etc/nginx/sites-enabled/
echo "✅ Site enabled"

# Test nginx configuration
echo ""
echo "🔍 Testing nginx configuration..."
if sudo nginx -t; then
    echo ""
    echo "✅ Nginx configuration is valid"
    echo ""
    echo "🔄 Restarting nginx..."
    sudo systemctl restart nginx
    
    if systemctl is-active --quiet nginx; then
        echo "✅ Nginx restarted successfully"
        echo ""
        echo "🎉 SSL Setup Complete!"
        echo ""
        echo "Your site is now accessible via HTTPS:"
        echo "  • https://synergytechhub.com"
        echo "  • https://*.synergytechhub.com"
        echo ""
        echo "Certificate valid until: $EXPIRES"
        echo ""
        echo "⚠️  Note: Make sure your Docker services are running on:"
        echo "  • Frontend: localhost:3000"
        echo "  • Backend: localhost:8080"
        echo ""
        echo "Update nginx config if your ports are different."
    else
        echo "❌ Failed to restart nginx"
        sudo systemctl status nginx
        exit 1
    fi
else
    echo "❌ Nginx configuration test failed"
    exit 1
fi
