#!/bin/bash
# Deploy updated backend with AdminUserInitializer fix

echo "🔧 Building backend on server..."
ssh -i ~/.ssh/id_rsa_synergytechhub ubuntu@51.210.127.169 << 'EOF'
cd /opt/synergytechhub/Project/backend

# Build with Maven
echo "📦 Running Maven build..."
./mvnw clean package -DskipTests

# Build Docker image
echo "🐳 Building Docker image..."
docker build -t project-backend:latest .

# Update main backend
echo "🔄 Updating main backend..."
cd /opt/synergytechhub/Project
docker-compose down backend
docker-compose up -d backend

# Update customer backends
echo "🔄 Updating customer backends..."
for customer_dir in /opt/synergy-customers/*/; do
    customer=$(basename "$customer_dir")
    echo "  - Updating $customer backend..."
    cd "$customer_dir"
    docker-compose down backend
    docker-compose up -d backend
done

echo "✅ Backend deployment complete!"
echo ""
echo "📋 Testing password initialization..."
sleep 5
docker logs testasdmm_backend 2>&1 | tail -20 | grep -E "(Created|already exists)"
EOF
