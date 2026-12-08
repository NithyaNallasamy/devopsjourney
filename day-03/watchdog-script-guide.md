# Production Self-Healing Watchdog Script (`watchdog.sh`)

A complete DevOps guide and line-by-line breakdown of a self-healing Bash watchdog script combining strict mode (`set -euo pipefail`), kernel file locking (`flock`), signal traps (`trap`), UTC logging, HTTP health probing, and automatic service recovery.

---

## 1. Complete Production Script (`watchdog.sh`)

```bash
#!/usr/bin/env bash
set -euo pipefail

# Configuration with safe defaults
TARGET_URL="\${1:-http://localhost:8080/health}"
SERVICE_NAME="\${2:-nginx}"
LOG_FILE="/tmp/watchdog_\${SERVICE_NAME}.log"

# Prevent overlapping executions using kernel-level file locking
exec 200>"/tmp/watchdog_\${SERVICE_NAME}.lock"
flock -n 200 || { echo "Another instance for \$SERVICE_NAME is already running. Exiting."; exit 0; }

TMP_RESPONSE=\$(mktemp)

# Ensure temporary file is always removed, even on error or SIGINT/SIGTERM
cleanup() {
    rm -f "\$TMP_RESPONSE"
}
trap cleanup EXIT INT TERM

log_msg() {
    echo "[\$(date -u '+%Y-%m-%dT%H:%M:%SZ')] \(1" \vert{} tee -a "\)LOG_FILE"
}

check_health() {
    local http_code
    # Capture HTTP status code without triggering set -e immediately on curl failure
    http_code=\$(curl -s -o "\(TMP_RESPONSE" -w "\%{http_code}" --max-time 5 "\)TARGET_URL" || echo "000")

    if [[ "\$http_code" == "200" ]]; then
        log_msg "OK: \$TARGET_URL returned HTTP 200."
        return 0
    else
        log_msg "ALERT: \(TARGET_URL failed with HTTP\)http_code."
        return 1
    fi
}

main() {
    if ! check_health; then
        log_msg "ACTION: Attempting restart of \$SERVICE_NAME..."
        if sudo systemctl restart "\$SERVICE_NAME"; then
            sleep 2
            if check_health; then
                log_msg "RECOVERED: \$SERVICE_NAME is healthy after restart."
                exit 0
            fi
        fi
        log_msg "CRITICAL: \$SERVICE_NAME failed recovery. Escalating."
        exit 2
    fi
}

main
```

---

## 2. Line-by-Line Architecture Breakdown

### A. Portable Shebang & Strict Mode
```bash
#!/usr/bin/env bash
set -euo pipefail
```
- **`#!/usr/bin/env bash`**: Locates `bash` dynamically in `$PATH` for cross-distro portability.
- **`set -euo pipefail`**: Exits immediately on unhandled errors (`-e`), blocks undefined variables (`-u`), and fails pipelines if any intermediate command fails (`-o pipefail`).

### B. Parameterized Config & Per-Service File Locking
```bash
TARGET_URL="\${1:-http://localhost:8080/health}"
SERVICE_NAME="\${2:-nginx}"
LOG_FILE="/tmp/watchdog_\${SERVICE_NAME}.log"

exec 200>"/tmp/watchdog_\${SERVICE_NAME}.lock"
flock -n 200 || { echo "Another instance for \$SERVICE_NAME is already running. Exiting."; exit 0; }
```
- **Safe Fallbacks (`${1:-...}`):** Supports custom targets (`./watchdog.sh http://localhost:3000/ping api`) while defaulting to `nginx` on port `8080`.
- **Per-Service Lock (`/tmp/watchdog_${SERVICE_NAME}.lock`):** Allows monitoring multiple distinct services simultaneously while preventing overlapping runs for the same service.
- **Clean Skip (`exit 0`):** Exits with `0` if another instance is already running so `cron` does not generate false error alerts.

### C. Multi-Signal Cleanup Trap
```bash
TMP_RESPONSE=\$(mktemp)

cleanup() {
    rm -f "\$TMP_RESPONSE"
}
trap cleanup EXIT INT TERM
```
- Creates a unique temporary file via `mktemp` and guarantees deletion on normal exit (`EXIT`), `Ctrl+C` (`INT`), or termination signals (`TERM`).

### D. Structured ISO-8601 UTC Logging
```bash
log_msg() {
    echo "[\$(date -u '+%Y-%m-%dT%H:%M:%SZ')] \(1" \vert{} tee -a "\)LOG_FILE"
}
```
- Prepends standardized UTC timestamps (`2026-12-08T08:30:00Z`) and writes simultaneously to stdout and `$LOG_FILE` via `tee -a`.

### E. Safe HTTP Status Probing (`check_health`)
```bash
check_health() {
    local http_code
    http_code=\$(curl -s -o "\(TMP_RESPONSE" -w "\%{http_code}" --max-time 5 "\)TARGET_URL" || echo "000")
```
- **`local http_code`**: Scopes the variable strictly inside `check_health`.
- **`-w "%{http_code}"`**: Extracts only the 3-digit HTTP status code (`200`, `502`, etc.) while `-o "$TMP_RESPONSE"` discards the response body to the temp file.
- **`|| echo "000"`**: Prevents `set -e` from aborting the script when `curl` fails due to connection refused or timeout, assigning `"000"` so `main` can proceed to recovery.

### F. Self-Healing & Escalation Flow (`main`)

| Scenario | Execution Path | Exit Code |
| :--- | :--- | :--- |
| **Healthy on first probe** | `check_health` returns `0` → logs `OK` → finishes cleanly | **`0`** |
| **Unhealthy → Restart succeeds** | Logs `ALERT` → restarts service → waits `2s` → second `check_health` passes → logs `RECOVERED` | **`0`** |
| **Unhealthy → Recovery fails** | Logs `ALERT` → restart fails or second `check_health` fails → logs `CRITICAL` → escalates | **`2`** |

---

## 3. Production Deployment Example (`cron`)

Schedule `watchdog.sh` to run every minute via `crontab -e`:
```cron
* * * * * /opt/scripts/watchdog.sh http://localhost:8080/health nginx
```

