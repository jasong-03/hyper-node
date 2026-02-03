#!/bin/bash
# Start Hyperliquid Non-Validator Node

set -e

CONTAINER_NAME="hyperliquid"
IMAGE="asia-docker.pkg.dev/velvety-byway-452606-f0/hyperliquid-non-validating-node/hyperliquid-non-validating-node"
DATA_DIR="/home/admin/hl_data"

echo "Starting Hyperliquid Non-Validator Node..."

# Create data directory if not exists
mkdir -p "$DATA_DIR"

# Check if container already exists
if docker ps -a --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
    echo "Container already exists, starting..."
    docker start "$CONTAINER_NAME"
else
    echo "Creating new container..."
    docker run -d \
        --name "$CONTAINER_NAME" \
        --restart unless-stopped \
        -v "$DATA_DIR:/root/hl/data" \
        "$IMAGE"
fi

echo "Waiting for node to start..."
sleep 5

# Show status
docker ps --filter "name=$CONTAINER_NAME"
echo ""
echo "Node started. Check logs with: docker logs $CONTAINER_NAME --tail 100"
