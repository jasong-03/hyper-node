#!/bin/bash
# Deploy script to setup everything on a fresh server
# Usage: ./deploy_to_server.sh <server_ip> [ssh_key_path] [service_account_json_path]
#
# Example:
#   ./deploy_to_server.sh 34.30.55.228 ~/.ssh/my_key /path/to/service-account.json

set -e

SERVER_IP="${1:?Usage: ./deploy_to_server.sh <server_ip> [ssh_key] [service_account.json]}"
SSH_KEY="${2:-~/.ssh/id_rsa}"
SERVICE_ACCOUNT_JSON="${3:-}"

echo "=========================================="
echo "Deploying Hyperliquid Node to $SERVER_IP"
echo "=========================================="

# Test connection
echo "Testing SSH connection..."
ssh -o ConnectTimeout=30 -o StrictHostKeyChecking=no -i "$SSH_KEY" admin@"$SERVER_IP" 'echo "Connected to $(hostname)"'

# Clone repo
echo ""
echo "=== 1. Cloning repository ==="
ssh -o StrictHostKeyChecking=no -i "$SSH_KEY" admin@"$SERVER_IP" '
cd /home/admin
rm -rf hyper-node 2>/dev/null || true
git clone https://github.com/jasong-03/hyper-node.git
cd hyper-node
chmod +x *.sh
echo "Repo cloned successfully"
ls -la
'

# Copy service account JSON if provided
if [ -n "$SERVICE_ACCOUNT_JSON" ] && [ -f "$SERVICE_ACCOUNT_JSON" ]; then
    echo ""
    echo "=== 2. Copying service account credentials ==="
    scp -o StrictHostKeyChecking=no -i "$SSH_KEY" "$SERVICE_ACCOUNT_JSON" admin@"$SERVER_IP":/home/admin/gcp-service-account.json
    ssh -o StrictHostKeyChecking=no -i "$SSH_KEY" admin@"$SERVER_IP" 'chmod 600 /home/admin/gcp-service-account.json && echo "Service account JSON copied"'
else
    echo ""
    echo "=== 2. Service account setup ==="
    echo "WARNING: No service account JSON provided."
    echo "Please manually create /home/admin/gcp-service-account.json on the server"
    echo "Or run: scp your-service-account.json admin@$SERVER_IP:/home/admin/gcp-service-account.json"
fi

# Setup and test
echo ""
echo "=== 3. Testing GCP authentication ==="
ssh -o StrictHostKeyChecking=no -i "$SSH_KEY" admin@"$SERVER_IP" '
if [ -f /home/admin/gcp-service-account.json ]; then
    gcloud auth activate-service-account --key-file=/home/admin/gcp-service-account.json 2>&1
    gcloud config set project gfi-455410 2>&1
    echo "GCS test:"
    gsutil ls gs://gfi-hyperliquid-data/ 2>&1 | head -3
else
    echo "Skipping - no service account JSON found"
fi
'

# Setup wallet and sync script
echo ""
echo "=== 4. Setting up wallet and sync script ==="
ssh -o StrictHostKeyChecking=no -i "$SSH_KEY" admin@"$SERVER_IP" '
cp /home/admin/hyper-node/wallet.txt /home/admin/wallet.txt 2>/dev/null || true
cp /home/admin/hyper-node/sync_filtered.sh /home/admin/sync_to_bigquery.sh
chmod +x /home/admin/sync_to_bigquery.sh
echo "Wallet count: $(wc -l < /home/admin/wallet.txt) addresses"
'

# Check/Start node
echo ""
echo "=== 5. Checking Hyperliquid node ==="
ssh -o StrictHostKeyChecking=no -i "$SSH_KEY" admin@"$SERVER_IP" '
if docker ps --format "{{.Names}}" | grep -q hyperliquid; then
    echo "Node already running:"
    docker ps --format "{{.Names}}: {{.Status}}"
else
    echo "Node not running. Start with:"
    echo "  cd /home/admin/hyper-node && ./deploy_hyperliquid.sh"
fi
'

# Setup cron
echo ""
echo "=== 6. Setting up cron job ==="
ssh -o StrictHostKeyChecking=no -i "$SSH_KEY" admin@"$SERVER_IP" '
if ! crontab -l 2>/dev/null | grep -q sync_to_bigquery.sh; then
    (crontab -l 2>/dev/null; echo "# Hyperliquid filtered sync - every 30 minutes"; echo "*/30 * * * * /home/admin/sync_to_bigquery.sh >> /home/admin/cron_sync.log 2>&1") | crontab -
    echo "Cron job added"
else
    echo "Cron job already exists"
fi
crontab -l
'

echo ""
echo "=========================================="
echo "Deployment complete!"
echo "=========================================="
echo ""
echo "Next steps:"
echo "1. If node not running: ssh admin@$SERVER_IP 'cd /home/admin/hyper-node && ./deploy_hyperliquid.sh'"
echo "2. Check logs: ssh admin@$SERVER_IP 'tail -f /home/admin/cron_sync.log'"
