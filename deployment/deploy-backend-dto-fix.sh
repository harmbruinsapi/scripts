#!/bin/bash
# Deploy updated backend with DTO fixes for bias monitoring, incidents, and feedback endpoints

echo "🔧 Building backend locally first..."
cd "$(dirname "$0")/../../main-backend"

# Build Maven project
echo "📦 Running Maven build locally..."
mvn clean install -DskipTests

if [ $? -ne 0 ]; then
    echo "❌ Local Maven build failed!"
    exit 1
fi

echo "✅ Local Maven build successful!"

echo ""
echo "🚀 Deploying to server..."
ssh -i ~/.ssh/id_rsa_synergytechhub ubuntu@51.210.127.169 << 'EOF'

cd /opt/synergytechhub/Project/main-backend

# Pull latest code
echo "📥 Pulling latest code from GitHub..."
git pull origin main

# Build with Maven
echo "📦 Running Maven build on server..."
mvn clean install -DskipTests

if [ $? -ne 0 ]; then
    echo "❌ Server Maven build failed!"
    exit 1
fi

# Build Docker image
echo "🐳 Building Docker image..."
docker build -t project-backend:latest -f Dockerfile.prod .

# Stop and remove old container
echo "🛑 Stopping old backend container..."
cd /opt/synergytechhub/Project
docker-compose down backend

# Start new backend
echo "🚀 Starting new backend..."
docker-compose up -d backend

# Wait for container to start
echo "⏳ Waiting for backend to start..."
sleep 10

# Check logs for errors
echo "📋 Backend startup logs:"
docker logs synergy-backend 2>&1 | tail -30

# Health check
echo ""
echo "🏥 Checking backend health..."
for i in {1..10}; do
    if curl -s http://localhost:8080/api/health > /dev/null 2>&1; then
        echo "✅ Backend is healthy!"
        exit 0
    fi
    echo "⏳ Attempt $i/10 - waiting for backend..."
    sleep 5
done

echo "❌ Backend health check failed!"
exit 1

EOF

exit_code=$?

if [ $exit_code -eq 0 ]; then
    echo ""
    echo "✅ Backend deployment complete!"
    echo ""
    echo "🧪 Testing endpoints:"
    echo "  - GET /api/v1/ai/bias-monitoring/metrics"
    echo "  - GET /api/v1/ai/bias-monitoring/four-fifths"
    echo "  - GET /api/v1/ai/bias-monitoring/trends"
    echo "  - GET /api/v1/ai/bias-monitoring/alerts"
    echo "  - GET /api/v1/ai/incidents"
    echo "  - GET /api/feedback/all"
else
    echo ""
    echo "❌ Backend deployment failed!"
    exit 1
fi
