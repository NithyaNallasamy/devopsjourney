#!/bin/bash
set -euo pipefail

LOCK_FILE="/tmp/devops_job.lock"

# Open file descriptor 200 and attempt a non-blocking exclusive lock (-n)
exec 200>"$LOCK_FILE"
flock -n 200 || { echo "[BLOCKED] Another instance of job.sh is already running! Exiting."; exit 1; }

echo "[SUCCESS] Lock acquired by PID $$. Starting 15-second critical task..."
for i in {1..15}; do
    echo "Working... ($i/15)"
    sleep 1
done
echo "[DONE] Task finished. Releasing lock."
