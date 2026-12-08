Day 3: Defensive Bash Scripting (Exit Codes, Traps, flock & Health Checks)

Goal: Move from ad-hoc administrative scripts to fault-tolerant, production-safe automation that handles errors predictably, prevents overlapping cron executions, and cleans up temporary resources automatically.

1. Core Defensive Bash Concepts

set -euo pipefail (Strict Mode):

-e (errexit): Exit immediately if any command returns a non-zero status.

-u (nounset): Treat unset variables as an immediate error instead of expanding them to empty strings.

-o pipefail: Force a pipeline to return the exit status of the rightmost command that failed, preventing silent failures (e.g., pg_dump | gzip).

Signal Traps (trap): Register a cleanup function on EXIT, INT, and TERM so temporary files or state artifacts are removed even if the script fails mid-run or is interrupted (Ctrl+C).

Kernel File Locking (exec + flock): Bind a lockfile to a dedicated file descriptor (200) and acquire a non-blocking exclusive lock (flock -n 200) so concurrent cron runs exit cleanly rather than colliding.

2. Hands-On Lab: Production Service Watchdog (service_watchdog.sh)

Step 1: Complete Watchdog Script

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



Step 2: How exec 200 and flock Prevent Race Conditions

exec 200>"/tmp/watchdog_${SERVICE_NAME}.lock": Opens the lockfile and attaches it to file descriptor 200 (avoiding 0, 1, and 2 used by stdin, stdout, and stderr) for the lifetime of the shell process.

flock -n 200: Requests a non-blocking (-n) exclusive lock from the Linux kernel. If another instance already holds the lock, flock fails immediately and the fallback exits cleanly with status 0.

Why this beats touch script.lock: Because the lock is tied to the kernel's open file table entry rather than the file's presence on disk, even a hard crash or kill -9 (SIGKILL) immediately releases the lock without leaving stale lockfiles behind.

Step 3: Failure Verification & Commit

chmod +x service_watchdog.sh

# Test failure path against an unused port
./service_watchdog.sh http://localhost:9999/health dummy_service
echo "Exit Code: $?"   # Expected: 2

# Verify trap cleaned up the mktemp file
ls -la /tmp/tmp.* 2>/dev/null || echo "Temp file cleanly removed."

# Commit to GitHub
git add .
git commit -m "Day 3: Add defensive service watchdog script with flock and trap cleanup"
git push



3. DevOps Interview Check-In

Question

"You put set -e at the top of a Bash script, yet a failing command inside an if condition or pipeline didn't stop the script. Why did that happen, and how do you prevent a silent failure in a pipe?"

Production Answer

Why if conditions ignore set -e:
By POSIX/Bash specification, set -e (errexit) is intentionally disabled inside conditional constructs (if, while, until, and the left side of && or ||) so scripts can branch on failure instead of aborting.

Production Gotcha: If you invoke a multi-line function inside an if statement (e.g., if ! check_health; then), set -e is suspended for every command inside that function as well. Keep helper functions called in conditionals concise and return explicit status codes.

Why pipelines hide errors & how to fix them:
By default, a pipeline (cmd1 | cmd2) returns only the exit status of the final command (cmd2). If pg_dump fails (exit 1) while piping into gzip (exit 0), set -e sees 0 and treats a corrupt/empty backup as successful.

The Fix: Add set -o pipefail (or set -euo pipefail) at the top of the script. pipefail forces the entire pipeline to return the exit code of the rightmost command that failed, allowing set -e to catch the failure immediately.
