#!/bin/bash
# Restore backup
sudo cp /etc/nginx/sites-available/customer-subdomains.conf.bak /etc/nginx/sites-available/customer-subdomains.conf

# Insert provisioning block after the root location in promotion server block
sudo sed -i '/server_name synergytechhub.com www.synergytechhub.com promotion.synergytechhub.com/,/^}$/ {
    /location \/ {/,/^    }$/ {
        /^    }$/a\
\
    # Provisioning Service\
    location /provisioning/ {\
        proxy_pass http://localhost:3500/;\
        proxy_http_version 1.1;\
        proxy_set_header Host $host;\
        proxy_set_header X-Real-IP $remote_addr;\
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;\
        proxy_set_header X-Forwarded-Proto $scheme;\
    }
    }
}' /etc/nginx/sites-available/customer-subdomains.conf

# Test nginx config
sudo nginx -t

# If successful, reload
if [ $? -eq 0 ]; then
    sudo systemctl reload nginx
    echo "Nginx reloaded successfully"
else
    echo "Nginx config test failed"
    exit 1
fi

# Test the endpoint
echo ""
echo "Testing provisioning endpoint:"
curl -I -H "Origin: https://synergytechhub.com" https://promotion.synergytechhub.com/provisioning/api/customers 2>&1 | head -15
