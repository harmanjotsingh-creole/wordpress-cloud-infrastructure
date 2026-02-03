#!/bin/bash
# Build and Push WordPress Demo API to ECR
set -e

REGION="us-east-1"
ACCOUNT_ID="211125635733"
REPO_NAME="wordpress-demo-api"
IMAGE_TAG="latest"
REPO_URL="${ACCOUNT_ID}.dkr.ecr.${REGION}.amazonaws.com/${REPO_NAME}"

echo "🔐 Logging in to ECR..."
aws ecr get-login-password --region $REGION --profile sandbox-20260110172239 | docker login --username AWS --password-stdin $REPO_URL

echo "🔨 Building Docker image..."
docker build -t $REPO_URL:$IMAGE_TAG .

echo "🚀 Pushing Docker image to ECR..."
docker push $REPO_URL:$IMAGE_TAG

echo "✅ Image pushed successfully: $REPO_URL:$IMAGE_TAG"
