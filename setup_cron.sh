#!/bin/bash
# Setup cron job for automatic data sync

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SYNC_SCRIPT="$SCRIPT_DIR/sync_filtered.sh"
LOG_FILE="/home/admin/cron_sync.log"

echo "Setting up cron job for Hyperliquid sync..."

# Make sync script executable
chmod +x "$SYNC_SCRIPT"

# Add cron job (every 30 minutes)
CRON_CMD="*/30 * * * * $SYNC_SCRIPT >> $LOG_FILE 2>&1"

# Check if cron job already exists
if crontab -l 2>/dev/null | grep -q "$SYNC_SCRIPT"; then
    echo "Cron job already exists"
else
    # Add to crontab
    (crontab -l 2>/dev/null; echo "# Hyperliquid filtered sync - every 30 minutes"; echo "$CRON_CMD") | crontab -
    echo "Cron job added"
fi

echo ""
echo "Current crontab:"
crontab -l

echo ""
echo "Sync will run every 30 minutes."
echo "Logs will be written to: $LOG_FILE"
