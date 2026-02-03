#!/bin/bash
# Hyperliquid Node Data Sync Script
# Syncs JSONL data from node to GCS and BigQuery (APPEND ONLY)

set -e

# Configuration
PROJECT_ID="gfi-455410"
BUCKET="gfi-hyperliquid-data"
DATASET="hl_dataset"
DATA_DIR="/home/hluser/hl/data"
CONTAINER_NAME="node_node_1"
SYNC_STATE_DIR="/home/admin/sync_state"
LOG_FILE="/home/admin/sync.log"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

# Ensure sync state directory exists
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

# Sync a single data type
sync_data_type() {
    local source_type=$1
    local target_table=$2

    log "Processing $source_type -> $target_table"

    # Get list of files from container
    local files=$(docker exec "$CONTAINER_NAME" find "$DATA_DIR/$source_type/hourly" -type f 2>/dev/null || echo "")

    if [ -z "$files" ]; then
        log "No files found for $source_type"
        return 0
    fi

    local tmp_dir="/tmp/hl_sync_$$"
    mkdir -p "$tmp_dir"

    echo "$files" | while IFS= read -r file_path; do
        if [ -z "$file_path" ]; then
            continue
        fi

        # Skip if already synced
        if is_synced "$file_path"; then
            continue
        fi

        # Extract date and hour from path
        local date_part=$(echo "$file_path" | grep -oP '\d{8}(?=/\d+$)')
        local hour_part=$(echo "$file_path" | grep -oP '\d+$')

        if [ -z "$date_part" ] || [ -z "$hour_part" ]; then
            log "Could not parse date/hour from: $file_path"
            continue
        fi

        local local_file="$tmp_dir/${source_type}_${date_part}_${hour_part}.jsonl"
        local gcs_path="gs://$BUCKET/$source_type/$date_part/${hour_part}.jsonl"

        # Copy from container
        log "Copying $file_path"
        docker cp "$CONTAINER_NAME:$file_path" "$local_file"

        # Upload to GCS
        log "Uploading to $gcs_path"
        gsutil -q cp "$local_file" "$gcs_path"

        # Load to BigQuery (APPEND)
        log "Loading to BigQuery: $DATASET.$target_table"
        bq load --source_format=NEWLINE_DELIMITED_JSON \
            --ignore_unknown_values \
            "$PROJECT_ID:$DATASET.$target_table" \
            "$gcs_path"

        # Mark as synced
        mark_synced "$file_path"
        log "Synced: $file_path"

        # Clean up local file
        rm -f "$local_file"
    done

    rm -rf "$tmp_dir"
    log "Completed $source_type"
    return 0
}

# Main sync function (NO raw_book_diffs)
sync_all() {
    log "========== Starting sync (APPEND ONLY) =========="

    sync_data_type "node_trades" "hl_trades"
    sync_data_type "node_order_statuses" "hl_order_statuses"

    log "========== Sync completed =========="
}

# Parse arguments
case "${1:-sync}" in
    sync)
        sync_all
        ;;
    *)
        echo "Usage: $0 sync"
        exit 1
        ;;
esac
