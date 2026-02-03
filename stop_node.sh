#!/bin/bash
# Stop Hyperliquid Non-Validator Node

CONTAINER_NAME="hyperliquid"

echo "Stopping Hyperliquid node..."
docker stop "$CONTAINER_NAME" 2>/dev/null || echo "Container not running"

echo "Node stopped."
