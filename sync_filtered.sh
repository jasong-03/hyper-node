#!/bin/bash
# Hyperliquid Node Data Sync Script with Wallet Filtering
# Syncs JSONL data filtered by wallet addresses to GCS and BigQuery
# Uses service account authentication via JSON key file

set -e

# Configuration
PROJECT_ID="gfi-455410"
BUCKET="gfi-hyperliquid-data"
DATASET="hl_dataset"
DATA_DIR="/root/hl/data"
CONTAINER_NAME="hyperliquid"
SYNC_STATE_DIR="/home/admin/sync_state"
LOG_FILE="/home/admin/sync.log"
WALLET_FILE="/home/admin/wallet.txt"

# Service Account Authentication
SERVICE_ACCOUNT_KEY="/home/admin/gcp-service-account.json"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

# Setup authentication using service account
setup_auth() {
    if [ -f "$SERVICE_ACCOUNT_KEY" ]; then
        log "Using service account: $SERVICE_ACCOUNT_KEY"
        export GOOGLE_APPLICATION_CREDENTIALS="$SERVICE_ACCOUNT_KEY"

        # Activate service account for gcloud/gsutil/bq commands
        gcloud auth activate-service-account --key-file="$SERVICE_ACCOUNT_KEY" --quiet 2>/dev/null || true
        gcloud config set project "$PROJECT_ID" --quiet 2>/dev/null || true
    else
        log "WARNING: Service account key not found at $SERVICE_ACCOUNT_KEY"
        log "Using default credentials (gcloud auth)"
    fi
}

# Ensure directories exist
mkdir -p "$SYNC_STATE_DIR"

# Check if file already synced
is_synced() {
    local file_path=$1
    local state_file="$SYNC_STATE_DIR/synced_files.txt"
    if [ -f "$state_file" ]; then
        grep -qF "$file_path" "$state_file" && return 0
    fi
    return 1
}

# Mark file as synced
mark_synced() {
    local file_path=$1
    echo "$file_path" >> "$SYNC_STATE_DIR/synced_files.txt"
}

# Filter trades by wallet addresses
filter_trades() {
    local input_file=$1
    local output_file=$2

    # Create grep pattern from wallet list (lowercase)
    local pattern=$(cat "$WALLET_FILE" | tr '[:upper:]' '[:lower:]' | tr '\n' '|' | sed 's/|$//')

    # Filter trades where any user in side_info matches our wallets
    grep -iE "$pattern" "$input_file" > "$output_file" 2>/dev/null || true
}

# Filter order statuses by wallet addresses
filter_orders() {
    local input_file=$1
    local output_file=$2

    # Create grep pattern from wallet list (lowercase)
    local pattern=$(cat "$WALLET_FILE" | tr '[:upper:]' '[:lower:]' | tr '\n' '|' | sed 's/|$//')

    # Filter orders where user matches our wallets
    grep -iE "\"user\":\"($pattern)\"" "$input_file" > "$output_file" 2>/dev/null || true
}

# Sync trades
sync_trades() {
    log "Processing node_trades -> hl_trades (filtered)"

    local files=$(docker exec "$CONTAINER_NAME" find "$DATA_DIR/node_trades/hourly" -type f 2>/dev/null || echo "")

    if [ -z "$files" ]; then
        log "No trade files found"
        return 0
    fi

    local tmp_dir="/tmp/hl_sync_$$"
    mkdir -p "$tmp_dir"

    echo "$files" | while IFS= read -r file_path; do
        if [ -z "$file_path" ]; then
            continue
        fi

        if is_synced "trades:$file_path"; then
            continue
        fi

        local date_part=$(echo "$file_path" | grep -oP '\d{8}(?=/\d+$)')
        local hour_part=$(echo "$file_path" | grep -oP '\d+$')

        if [ -z "$date_part" ] || [ -z "$hour_part" ]; then
            continue
        fi

        local raw_file="$tmp_dir/raw_trades.jsonl"
        local filtered_file="$tmp_dir/filtered_trades.jsonl"
        local gcs_path="gs://$BUCKET/filtered_trades/$date_part/${hour_part}.jsonl"

        log "Copying $file_path"
        docker cp "$CONTAINER_NAME:$file_path" "$raw_file"

        log "Filtering by 196 wallets..."
        filter_trades "$raw_file" "$filtered_file"

        local line_count=$(wc -l < "$filtered_file" 2>/dev/null || echo "0")
        log "Filtered: $line_count trades"

        if [ "$line_count" -gt 0 ]; then
            log "Uploading to $gcs_path"
            gsutil -q cp "$filtered_file" "$gcs_path"

            log "Loading to BigQuery: $DATASET.hyper_node_wallet_trade"
            bq load --source_format=NEWLINE_DELIMITED_JSON \
                --ignore_unknown_values \
                "$PROJECT_ID:$DATASET.hyper_node_wallet_trade" \
                "$gcs_path" 2>&1 || log "BQ load error (may be schema issue)"
        fi

        mark_synced "trades:$file_path"
        rm -f "$raw_file" "$filtered_file"
    done

    rm -rf "$tmp_dir"
    log "Completed trades sync"
}

# Sync order statuses
sync_orders() {
    log "Processing node_order_statuses -> hl_order_statuses (filtered)"

    local files=$(docker exec "$CONTAINER_NAME" find "$DATA_DIR/node_order_statuses/hourly" -type f 2>/dev/null || echo "")

    if [ -z "$files" ]; then
        log "No order files found"
        return 0
    fi

    local tmp_dir="/tmp/hl_sync_$$"
    mkdir -p "$tmp_dir"

    echo "$files" | while IFS= read -r file_path; do
        if [ -z "$file_path" ]; then
            continue
        fi

        if is_synced "orders:$file_path"; then
            continue
        fi

        local date_part=$(echo "$file_path" | grep -oP '\d{8}(?=/\d+$)')
        local hour_part=$(echo "$file_path" | grep -oP '\d+$')

        if [ -z "$date_part" ] || [ -z "$hour_part" ]; then
            continue
        fi

        local raw_file="$tmp_dir/raw_orders.jsonl"
        local filtered_file="$tmp_dir/filtered_orders.jsonl"
        local gcs_path="gs://$BUCKET/filtered_orders/$date_part/${hour_part}.jsonl"

        log "Copying $file_path"
        docker cp "$CONTAINER_NAME:$file_path" "$raw_file"

        log "Filtering by 196 wallets..."
        filter_orders "$raw_file" "$filtered_file"

        local line_count=$(wc -l < "$filtered_file" 2>/dev/null || echo "0")
        log "Filtered: $line_count orders"

        if [ "$line_count" -gt 0 ]; then
            log "Uploading to $gcs_path"
            gsutil -q cp "$filtered_file" "$gcs_path"

            log "Loading to BigQuery: $DATASET.hyper_node_wallet_statuses"
            bq load --source_format=NEWLINE_DELIMITED_JSON \
                --ignore_unknown_values \
                "$PROJECT_ID:$DATASET.hyper_node_wallet_statuses" \
                "$gcs_path" 2>&1 || log "BQ load error (may be schema issue)"
        fi

        mark_synced "orders:$file_path"
        rm -f "$raw_file" "$filtered_file"
    done

    rm -rf "$tmp_dir"
    log "Completed orders sync"
}

# Main
log "========== Starting filtered sync (196 wallets) =========="

# Setup authentication
setup_auth

sync_trades
sync_orders
log "========== Sync completed =========="
