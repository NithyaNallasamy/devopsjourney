#!/usr/bin/env bash
set -euo pipefail

TARGET_HOST="${1:-github.com}"
TARGET_PORT="${2:-443}"
LOCAL_PORT="${3:-}"
TARGET_URL="https://${TARGET_HOST}"

echo "=== Network & HTTP Triage: ${TARGET_HOST}:${TARGET_PORT} ==="

echo -e "\n--- 1. DNS Resolution (dig) ---"
if command -v dig >/dev/null 2>&1; then
    dig +short "$TARGET_HOST" || echo "DNS lookup failed"
else
    getent ahosts "$TARGET_HOST" | awk '{print $1}' | sort -u
fi

echo -e "\n--- 2. TCP Port Reachability ---"
if timeout 3 bash -c "</dev/tcp/${TARGET_HOST}/${TARGET_PORT}" 2>/dev/null; then
    echo "SUCCESS: TCP connection to ${TARGET_HOST}:${TARGET_PORT} established."
else
    echo "FAILED: Cannot reach ${TARGET_HOST}:${TARGET_PORT} (firewall, routing, or service down)."
    exit 1
fi

echo -e "\n--- 3. HTTP/TLS Latency Breakdown (curl) ---"
curl -s -o /dev/null -w \
"HTTP Status:      %{http_code}\n\
DNS Lookup:       %{time_namelookup}s\n\
TCP Connect:      %{time_connect}s\n\
TLS Handshake:    %{time_appconnect}s\n\
Time to 1st Byte: %{time_starttransfer}s\n\
Total Time:       %{time_total}s\n" \
--max-time 10 "$TARGET_URL"

if [[ -n "$LOCAL_PORT" ]]; then
    echo -e "\n--- 4. Local Port & Process Audit (ss) ---"
    if sudo ss -tulnp | grep -q ":${LOCAL_PORT}\b"; then
        sudo ss -tulnp | grep ":${LOCAL_PORT}\b"
    else
        echo "Port ${LOCAL_PORT} is free (nothing listening)."
    fi
fi
