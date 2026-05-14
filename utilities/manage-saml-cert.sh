#!/bin/bash
# SAML Certificate Management Integration Script

cd Project/backend

# Check if SAML certificate manager exists
if [ -f "scripts/saml-cert-manager.sh" ]; then
    echo "Running SAML certificate auto-renewal check..."
    bash scripts/saml-cert-manager.sh auto
else
    echo "SAML certificate manager not found at scripts/saml-cert-manager.sh"
    echo "Creating basic SAML certificate..."
    
    # Create certs directory if it doesn't exist
    mkdir -p certs
    
    # Generate basic SAML certificate if none exists
    if [ ! -f "certs/saml.crt" ]; then
        openssl req -x509 -newkey rsa:2048 -keyout "certs/saml.key" -out "certs/saml.crt" \
            -days 365 -nodes \
            -subj "/CN=synergytechhub-saml/O=SynergyTechHub/C=US"
        
        chmod 644 "certs/saml.crt"
        chmod 600 "certs/saml.key"
        echo "Basic SAML certificate created at certs/saml.crt"
    else
        echo "SAML certificate already exists"
    fi
fi

cd ../..