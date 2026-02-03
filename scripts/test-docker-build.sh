#!/bin/bash
# Test Docker Build Locally
# This script tests the Docker build for WordPress

set -e

echo "🐳 Testing WordPress Docker Build Locally"
echo "================================="
echo ""

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check if Docker is available
if ! command -v docker &> /dev/null; then
    echo -e "${RED}❌ Docker is not installed or not in PATH${NC}"
    exit 1
fi

echo -e "${GREEN}✅ Docker is available${NC}"
docker --version
echo ""

# Get the repository root directory
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

# Check if Dockerfile exists
if [ ! -f "Dockerfile" ]; then
    echo -e "${RED}❌ Dockerfile not found at repository root${NC}"
    exit 1
fi

IMAGE_TAG="test-wordpress:latest"

# Build the Docker image
echo "🔨 Building Docker image..."
if docker build -t "$IMAGE_TAG" .; then
    echo -e "${GREEN}✅ Docker build succeeded!${NC}"
else
    echo -e "${RED}❌ Docker build failed!${NC}"
    exit 1
fi

# Test running the container
echo "🚀 Testing container startup (10 second wait)..."
CONTAINER_NAME="test-wordpress-container"
docker rm -f "$CONTAINER_NAME" 2>/dev/null || true

if docker run -d --name "$CONTAINER_NAME" -p 3000:3000 "$IMAGE_TAG"; then
    echo -e "${GREEN}✅ Container started${NC}"
    sleep 10
    
    if docker ps --filter "name=$CONTAINER_NAME" --format "{{.Names}}" | grep -q "^$CONTAINER_NAME$"; then
        echo -e "${GREEN}✅ Container is running${NC}"
        echo "📋 Checking endpoint..."
        if curl -s -I http://localhost:3000 | grep -q "200\|301\|302"; then
             echo -e "${GREEN}✅ HTTP Endpoint responded${NC}"
        else
             echo -e "${YELLOW}⚠️  HTTP Endpoint did not return 200/301/302 (Check logs)${NC}"
        fi
        docker rm -f "$CONTAINER_NAME" > /dev/null
    else
        echo -e "${RED}❌ Container stopped unexpectedly${NC}"
        docker logs "$CONTAINER_NAME"
        docker rm -f "$CONTAINER_NAME" > /dev/null
        exit 1
    fi
else
    echo -e "${RED}❌ Failed to start container${NC}"
    exit 1
fi

echo ""
echo "✅ Test Complete"
