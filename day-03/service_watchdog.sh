#!/usr/bin/env bash
set -euo pipefail

# Configuration with safe defaults
TARGET_URL="${1:-http://localhost:8080/health}"
SERVICE_NAME="${2:-nginx}"
LOG_FILE="/tmp/watchdog_${SERVICE_NAME}.log"

# Prevent overlapping executions using kernel-level file locking
exec 200>"/tmp/watchdog_${SERVICE_NAME}.lock"
flock -n 200 || { echo "Another instance for $SERVICE_NAME is already running. Exiting."; exit 0; }

TMP_RESPONSE=$(mktemp)

# Ensure temporary file is always removed, even on error or SIGINT/SIGTERM
cleanup() {
    rm -f "$TMP_RESPONSE"
}
trap cleanup EXIT INT TERM

log_msg() {
    echo "[$(date -u '+%Y-%m-%dT%H:%M:%SZ')] $1" | tee -a "$LOG_FILE"
}

check_health() {
    local http_code
    # Capture HTTP status code without triggering set -e immediately on curl failure
    http_code=$(curl -s -o "$TMP_RESPONSE" -w "%{http_code}" --max-time 5 "$TARGET_URL" || echo "000")

    if [[ "$http_code" == "200" ]]; then
        log_msg "OK: $TARGET_URL returned HTTP 200."
        return 0
    else
        log_msg "ALERT: $TARGET_URL failed with HTTP $http_code."
        return 1
    fi
}

main() {
    if ! check_health; then
        log_msg "ACTION: Attempting restart of $SERVICE_NAME..."
        if sudo systemctl restart "$SERVICE_NAME"; then
            sleep 2
            if check_health; then
                log_msg "RECOVERED: $SERVICE_NAME is healthy after restart."
                exit 0
            fi
        fi
        log_msg "CRITICAL: $SERVICE_NAME failed recovery. Escalating."
        exit 2
    fi
}

main


