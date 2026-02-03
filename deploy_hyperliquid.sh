#!/bin/bash
set -e

# Hyperliquid Node Deployment Script (Docker Version)
# Target: Debian 12 / Ubuntu (Any version supporting Docker)
# Reason: Resolves GLIBC incompatibility on older distros by using Ubuntu 24.04 container.

echo ">>> Starting Hyperliquid Node Setup (Docker Method)..."

# 1. Install Docker if missing
if ! command -v docker &> /dev/null; then
    echo ">>> Docker not found. Installing..."
    # Add Docker's official GPG key:
    sudo apt-get update
    sudo apt-get install -y ca-certificates curl gnupg
    sudo install -m 0755 -d /etc/apt/keyrings
    # Cleanup previous key if exists to avoid conflict
    sudo rm -f /etc/apt/keyrings/docker.gpg
    curl -fsSL https://download.docker.com/linux/debian/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
    sudo chmod a+r /etc/apt/keyrings/docker.gpg

    # Add the repository to Apt sources:
    echo \
      "deb [arch=\"$(dpkg --print-architecture)\" signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/debian \
      $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
      sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

    sudo apt-get update
    sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
else
    echo ">>> Docker is already installed."
fi

# 2. Prepare Host Data Directory
DATA_DIR="$HOME/hl-data"
mkdir -p "$DATA_DIR"
echo ">>> Data directory: $DATA_DIR"

# 3. Configure Peers (Host Side)
echo ">>> Fetching gossip root peers..."
GOSSIP_CONFIG="$DATA_DIR/override_gossip_config.json"
curl -s -X POST --header "Content-Type: application/json" --data '{ "type": "gossipRootIps" }' https://api.hyperliquid.xyz/info > "$GOSSIP_CONFIG"

# Validate JSON
if ! jq -e . "$GOSSIP_CONFIG" >/dev/null 2>&1; then
    sudo apt-get install -y jq
    if ! jq -e . "$GOSSIP_CONFIG" >/dev/null 2>&1; then
        echo "Error: Failed to fetch valid JSON for gossip config."
        exit 1
    fi
fi
echo ">>> Gossip config saved."

# 4. Create Docker Context
BUILD_DIR="$HOME/hl-docker-build"
mkdir -p "$BUILD_DIR"
cd "$BUILD_DIR"

# Create Dockerfile
cat <<EOF > Dockerfile
FROM ubuntu:24.04
RUN apt-get update && apt-get install -y curl ca-certificates jq gnupg && rm -rf /var/lib/apt/lists/*
WORKDIR /root

# Download Visor
RUN curl -sL "https://binaries.hyperliquid.xyz/Mainnet/hl-visor" -o hl-visor && chmod a+x hl-visor

# Configure Chain
RUN echo '{"chain": "Mainnet"}' > visor.json

# Download and Import GPG Key
RUN curl -sL https://raw.githubusercontent.com/hyperliquid-dex/node/main/pub_key.asc -o pub_key.asc && \
    gpg --import pub_key.asc

# Entrypoint
CMD ["./hl-visor", "run-non-validator"]
EOF

# 5. Build Image
echo ">>> Building Docker image (hyperliquid-node)..."
sudo docker build -t hyperliquid-node .

# 6. Stop/Remove Previous Container
echo ">>> Stopping any existing container..."
sudo docker rm -f hyperliquid || true

# 7. Run Container
echo ">>> Starting Container..."
sudo docker run -d \
  --name hyperliquid \
  --restart always \
  --network host \
  -v "$GOSSIP_CONFIG":/root/override_gossip_config.json \
  -v "$DATA_DIR/hl":/root/hl \
  hyperliquid-node

echo ">>> Setup Complete!"
echo ">>> Logs: sudo docker logs -f hyperliquid"
