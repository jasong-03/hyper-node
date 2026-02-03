#!/bin/bash
# Initial setup script for Hyperliquid Node on GCP VM

set -e

echo "=== Hyperliquid Node Setup ==="
echo ""

# Check if running as root or with sudo
if [ "$EUID" -eq 0 ]; then
    SUDO=""
else
    SUDO="sudo"
fi

# Update system
echo "1. Updating system packages..."
$SUDO apt-get update -qq

# Install Docker if not present
if ! command -v docker &> /dev/null; then
    echo "2. Installing Docker..."
    $SUDO apt-get install -y docker.io
    $SUDO systemctl enable docker
    $SUDO systemctl start docker
    $SUDO usermod -aG docker $USER
    echo "   Docker installed. You may need to log out and back in for group changes."
else
    echo "2. Docker already installed."
fi

# Install Google Cloud SDK if not present
if ! command -v gcloud &> /dev/null; then
    echo "3. Installing Google Cloud SDK..."
    $SUDO apt-get install -y apt-transport-https ca-certificates gnupg curl
    curl https://packages.cloud.google.com/apt/doc/apt-key.gpg | $SUDO gpg --dearmor -o /usr/share/keyrings/cloud.google.gpg
    echo "deb [signed-by=/usr/share/keyrings/cloud.google.gpg] https://packages.cloud.google.com/apt cloud-sdk main" | $SUDO tee -a /etc/apt/sources.list.d/google-cloud-sdk.list
    $SUDO apt-get update -qq
    $SUDO apt-get install -y google-cloud-cli
else
    echo "3. Google Cloud SDK already installed."
fi

# Make scripts executable
echo "4. Making scripts executable..."
chmod +x *.sh

# Create data directory
echo "5. Creating data directory..."
mkdir -p /home/admin/hl_data

# Check for wallet.txt
if [ ! -f "wallet.txt" ]; then
    echo ""
    echo "WARNING: wallet.txt not found!"
    echo "Please create wallet.txt with the wallet addresses you want to track (one per line)."
fi

echo ""
echo "=== Setup Complete ==="
echo ""
echo "Next steps:"
echo "1. Configure gcloud: gcloud auth login"
echo "2. Add wallet addresses to wallet.txt"
echo "3. Start the node: ./start_node.sh"
echo "4. Setup auto-sync: ./setup_cron.sh"
