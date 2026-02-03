#!/bin/bash
# Generate GCP service account JSON from environment variables or .env file
# Usage: ./create_service_account_json.sh [output_path]

OUTPUT_FILE="${1:-/home/admin/gcp-service-account.json}"

# Load .env file if exists
ENV_FILE="$(dirname "$0")/.env"
if [ -f "$ENV_FILE" ]; then
    echo "Loading credentials from $ENV_FILE"

    # Parse .env file (handles multi-line private_key)
    PROJECT_ID=$(grep "^project_id" "$ENV_FILE" | cut -d'=' -f2- | tr -d ' "')
    PRIVATE_KEY_ID=$(grep "^private_key_id" "$ENV_FILE" | cut -d'=' -f2- | tr -d ' "')
    CLIENT_EMAIL=$(grep "^client_email" "$ENV_FILE" | cut -d'=' -f2- | tr -d ' "')
    CLIENT_ID=$(grep "^client_id" "$ENV_FILE" | cut -d'=' -f2- | tr -d ' "')

    # Extract private key (handles the escaped newlines)
    PRIVATE_KEY=$(grep "^private_key" "$ENV_FILE" | cut -d'=' -f2- | sed 's/^ *"//;s/"$//')
fi

# Validate required fields
if [ -z "$PROJECT_ID" ] || [ -z "$PRIVATE_KEY_ID" ] || [ -z "$CLIENT_EMAIL" ] || [ -z "$PRIVATE_KEY" ]; then
    echo "ERROR: Missing required credentials"
    echo "Required: PROJECT_ID, PRIVATE_KEY_ID, CLIENT_EMAIL, PRIVATE_KEY"
    exit 1
fi

# Create JSON file
cat > "$OUTPUT_FILE" << EOF
{
  "type": "service_account",
  "project_id": "$PROJECT_ID",
  "private_key_id": "$PRIVATE_KEY_ID",
  "private_key": "$PRIVATE_KEY",
  "client_email": "$CLIENT_EMAIL",
  "client_id": "$CLIENT_ID",
  "auth_uri": "https://accounts.google.com/o/oauth2/auth",
  "token_uri": "https://oauth2.googleapis.com/token",
  "auth_provider_x509_cert_url": "https://www.googleapis.com/oauth2/v1/certs",
  "client_x509_cert_url": "https://www.googleapis.com/robot/v1/metadata/x509/${CLIENT_EMAIL//@/%40}",
  "universe_domain": "googleapis.com"
}
EOF

# Set secure permissions
chmod 600 "$OUTPUT_FILE"

echo "Service account JSON created at: $OUTPUT_FILE"
echo "Project: $PROJECT_ID"
echo "Client Email: $CLIENT_EMAIL"
