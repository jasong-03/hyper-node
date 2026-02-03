# Hyperliquid Non-Validator Node + BigQuery Sync

This repository contains scripts to run a Hyperliquid non-validator node and sync filtered trade/order data to Google BigQuery.

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                        GCP VM (Ubuntu)                          │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │              Docker: Hyperliquid Node                    │   │
│  │  - Syncs blockchain data                                 │   │
│  │  - Stores trades in /root/hl/data/node_trades/          │   │
│  │  - Stores orders in /root/hl/data/node_order_statuses/  │   │
│  └─────────────────────────────────────────────────────────┘   │
│                              │                                  │
│                              ▼                                  │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │              Cron: sync_to_bigquery.sh                   │   │
│  │  - Runs every 30 minutes                                 │   │
│  │  - Filters by wallet addresses                           │   │
│  │  - Uploads to GCS bucket                                 │   │
│  └─────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│                    Google Cloud Storage                         │
│  gs://gfi-hyperliquid-data/                                     │
│  ├── filtered_trades/YYYYMMDD/H.jsonl                          │
│  └── filtered_orders/YYYYMMDD/H.jsonl                          │
└─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│                       BigQuery                                  │
│  Dataset: hyperliquid_data                                      │
│  ├── hl_trades (External table from GCS)                       │
│  └── hl_order_statuses (External table from GCS)               │
└─────────────────────────────────────────────────────────────────┘
```

## Prerequisites

- GCP VM with Ubuntu 22.04+
- Docker installed
- Google Cloud SDK (`gcloud`) configured
- Service account with BigQuery and GCS permissions

## Quick Setup

```bash
# 1. Clone this repo
git clone https://github.com/jasong-03/hyper-node.git
cd hyper-node

# 2. Run setup script
chmod +x setup.sh
./setup.sh

# 3. Configure wallets to track
nano wallets.txt

# 4. Start the node
./start_node.sh

# 5. Setup cron for auto-sync
./setup_cron.sh
```

## Files

| File | Description |
|------|-------------|
| `deploy_hyperliquid.sh` | Full deployment script (builds Docker image from scratch) |
| `Dockerfile` | Docker image definition for Hyperliquid node |
| `setup.sh` | Initial VM setup script (installs Docker, gcloud, etc.) |
| `start_node.sh` | Start the Hyperliquid node container |
| `stop_node.sh` | Stop the node container |
| `sync_to_bigquery.sh` | Basic sync script (full data, no filtering) |
| `sync_filtered.sh` | Filtered sync by wallet addresses (recommended) |
| `setup_cron.sh` | Setup cron job for automatic syncing |
| `wallet.txt` | List of wallet addresses to track (one per line) |
| `docker-compose.yml` | Docker Compose configuration |

## Configuration

### Environment Variables

Set these in your environment or create a `.env` file:

```bash
# GCS bucket for storing filtered data
GCS_BUCKET=gs://your-bucket-name

# BigQuery dataset
BQ_DATASET=hyperliquid_data

# Path to wallets file
WALLETS_FILE=/home/admin/wallets.txt
```

### Wallet List

Add wallet addresses to track in `wallets.txt`:

```
0x1234567890abcdef1234567890abcdef12345678
0xabcdef1234567890abcdef1234567890abcdef12
```

## BigQuery Schema

### hl_trades

| Field | Type | Description |
|-------|------|-------------|
| coin | STRING | Trading pair (e.g., "BTC", "ETH") |
| side | STRING | "A" (ask/sell) or "B" (bid/buy) |
| px | STRING | Price |
| sz | STRING | Size |
| time | INTEGER | Timestamp in milliseconds |
| hash | STRING | Transaction hash |
| tid | INTEGER | Trade ID |
| users | ARRAY<STRING> | Wallet addresses involved |

### hl_order_statuses

| Field | Type | Description |
|-------|------|-------------|
| order | RECORD | Order details |
| status | STRING | Order status |
| statusTimestamp | INTEGER | Status update timestamp |

## Monitoring

### Check node status
```bash
docker logs hyperliquid --tail 100
```

### Check sync status
```bash
tail -f /home/admin/cron_sync.log
```

### Check data in BigQuery
```sql
-- Recent trades
SELECT * FROM `your-project.hyperliquid_data.hl_trades`
WHERE time > UNIX_MILLIS(TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 1 HOUR))
LIMIT 100;

-- Trade count by wallet
SELECT user, COUNT(*) as trade_count
FROM `your-project.hyperliquid_data.hl_trades`,
UNNEST(users) as user
GROUP BY user
ORDER BY trade_count DESC;
```

## Troubleshooting

### Node not syncing
```bash
# Check if node is running
docker ps

# Check node logs
docker logs hyperliquid --tail 200

# Restart node
docker restart hyperliquid
```

### Sync script failing
```bash
# Check cron log
tail -50 /home/admin/cron_sync.log

# Run sync manually
./sync_to_bigquery.sh
```

### Permission issues
```bash
# Re-authenticate gcloud
gcloud auth login
gcloud auth application-default login
```

## License

MIT
