# Exit Codes, Traps & Automated Health Checks in Linux

A practical DevOps guide covering how exit codes report status, how Bash traps guarantee cleanup, and how automated health checks keep services self-healing.

---

## 1. Exit Codes (`$?`): Reporting Success or Failure

Every Linux command or script finishes by returning an integer between **`0` and `255`** to the operating system:
- **`0`**: Success (everything worked as expected).
- **`1`–`255`**: Failure (non-zero values indicate different types of errors).

### Common DevOps Exit Codes

| Exit Code | Meaning | Common Cause |
| :--- | :--- | :--- |
| **`0`** | Success | Command completed normally |
| **`1`** | General error | Catch-all failure (e.g., `grep` found no matches, or script ran `exit 1`) |
| **`2`** | Misuse of shell command | Invalid flag or syntax error |
| **`126`** | Command cannot execute | File lacks execute permissions (`chmod +x`) |
| **`127`** | Command not found | Typo in command name or binary not in `$PATH` |
| **`130`** | Terminated by `Ctrl+C` | User sent `SIGINT` (`128 + 2`) |
| **`137`** | Forcefully killed (`SIGKILL`) | Out-of-Memory (OOM) killer or `kill -9` (`128 + 9`) |
| **`143`** | Graceful termination (`SIGTERM`) | `systemctl stop` or container shutdown (`128 + 15`) |

### Inspecting and Returning Exit Codes
- **Check the exit code of the last executed command using `$?`:**
  ```bash
  curl -sf http://localhost:8080/health
  echo \$?   # Prints 0 if healthy, or non-zero if unreachable/error
  ```

- **Return explicit exit codes from scripts** so CI/CD pipelines (GitHub Actions, Jenkins) know whether to pass or fail:
  ```bash
  if [[ ! -f "config.yaml" ]]; then
      echo "Error: config.yaml is missing."
      exit 1
  fi
  exit 0
  ```

---

## 2. Traps (`trap`): Guaranteed Cleanup on Exit or Crash

A **`trap`** is a Bash signal handler that executes a cleanup command or function whenever a script exits—whether it finishes normally, fails due to `set -e`, or is interrupted by `Ctrl+C` (`SIGINT`).

### Practical Cleanup Trap Example

```bash
#!/bin/bash
set -euo pipefail

TMP_DIR=\$(mktemp -d)
LOCK_FILE="/tmp/deploy.lock"
touch "\$LOCK_FILE"

cleanup() {
    echo "Running cleanup..."
    rm -rf "\(TMP_DIR" "\)LOCK_FILE"
}

# Register cleanup() to run on EXIT (covers normal exit, errors, and Ctrl+C)
trap cleanup EXIT

echo "Working inside \$TMP_DIR..."
# Even if a command fails below, cleanup() is guaranteed to run
cp /nonexistent/file "\$TMP_DIR/"
```

- **`trap cleanup EXIT`**: The standard pattern in Bash scripts—handles normal completion, command errors, and manual termination in one line.

---

## 3. Automated Health Checks: Verifying Real Readiness

A service can show `active (running)` in `systemctl` while being frozen, deadlocked, or returning HTTP `500` errors. **Automated health checks** actively probe an application's functionality and trigger alerts or restarts upon failure.

### Common Production Use Cases
1. **Cron / `systemd` Timers:** Periodically run a health-check script to restart unresponsive services on VMs.
2. **Load Balancers (AWS ALB, Nginx):** Probe `/health` endpoints to remove unhealthy instances from traffic rotation.
3. **Containers & Kubernetes (`HEALTHCHECK` / `livenessProbe`):** Automatically restart containers that fail HTTP or TCP checks.

### Complete Example: Health Check Combining Exit Codes & Traps

Save as `healthcheck.sh`:

```bash
#!/bin/bash
set -euo pipefail

URL="\${1:-http://localhost:8080/health}"
SERVICE_NAME="nginx"
TMP_RESPONSE=\$(mktemp)

# Always delete temporary response file when script exits
trap 'rm -f "\$TMP_RESPONSE"' EXIT

# Probe endpoint (-s silent, -f fail on HTTP 4xx/5xx, -m 5s timeout)
if curl -sfm 5 "URL" -o "TMP_RESPONSE"; then
    echo "OK: \$URL is healthy."
    exit 0
else
    EXIT_CODE=\$?
    echo "CRITICAL: Health check failed for \$URL (curl exit code: \(EXIT_CODE). Restarting \)SERVICE_NAME..."
    sudo systemctl restart "\$SERVICE_NAME"
    exit 1
fi
```

---

## 4. How They Work Together

1. **Health Check** actively tests the service (`curl`, `pg_isready`, or TCP check).
2. **Exit Code** (`0` vs. non-zero) communicates pass/fail status to scripts, timers, or CI/CD runners.
3. **Trap** ensures temporary files and lock files are cleaned up regardless of how the script ends.



### healthcheck-script-explained

# Line-by-Line Breakdown: `healthcheck.sh`

An automated monitoring and self-healing Bash script that probes an HTTP endpoint, restarts a `systemd` service if the check fails, and cleans up temporary files automatically.

---

## Complete Script (`healthcheck.sh`)

```bash
#!/bin/bash
set -euo pipefail

URL="\${1:-http://localhost:8080/health}"
SERVICE_NAME="nginx"
TMP_RESPONSE=\$(mktemp)

# Always delete temporary response file when script exits
trap 'rm -f "\$TMP_RESPONSE"' EXIT

# Probe endpoint (-s silent, -f fail on HTTP 4xx/5xx, -m 5s timeout)
if curl -sfm 5 "URL" -o "TMP_RESPONSE"; then
    echo "OK: \$URL is healthy."
    exit 0
else
    EXIT_CODE=\$?
    echo "CRITICAL: Health check failed for \$URL (curl exit code: \(EXIT_CODE). Restarting \)SERVICE_NAME..."
    sudo systemctl restart "\$SERVICE_NAME"
    exit 1
fi
```

---

## 1. Script Header & Strict Safety Mode

```bash
#!/bin/bash
set -euo pipefail
```

- **`#!/bin/bash`**: Instructs Linux to execute the script using the Bash interpreter.
- **`set -e`**: Exits immediately if any unhandled command returns a non-zero exit code.
- **`set -u`**: Treats unset variables as an error instead of silently expanding them to empty strings.
- **`set -o pipefail`**: Ensures a pipeline (`cmd1 | cmd2`) fails if *any* command in the chain fails, rather than masking errors behind the final command's exit code.

---

## 2. Configuration & Temporary File Setup

```bash
URL="\${1:-http://localhost:8080/health}"
SERVICE_NAME="nginx"
TMP_RESPONSE=\$(mktemp)
```

- **`URL="${1:-http://localhost:8080/health}"`**: Uses the first CLI argument (`$1`) if supplied (e.g., `./healthcheck.sh http://example.com`), or defaults to `http://localhost:8080/health`.
- **`SERVICE_NAME="nginx"`**: Specifies the `systemd` unit to restart if the probe fails.
- **`TMP_RESPONSE=$(mktemp)`**: Safely creates a uniquely named temporary file in `/tmp/` (e.g., `/tmp/tmp.x8K2mP`) to capture the HTTP response body without filename collisions.

---

## 3. Guaranteed Cleanup with `trap`

```bash
trap 'rm -f "\$TMP_RESPONSE"' EXIT
```

- Registers an `EXIT` signal handler so `rm -f "$TMP_RESPONSE"` runs automatically whenever the script terminates—whether it succeeds (`exit 0`), fails (`exit 1`), encounters an error, or is interrupted with `Ctrl+C` (`SIGINT`).

---

## 4. Probing the Endpoint (`if curl ...`)

```bash
if curl -sfm 5 "URL" -o "TMP_RESPONSE"; then
    echo "OK: \$URL is healthy."
    exit 0
```

- **`if curl ...`**: Evaluates the exit code of `curl`. A `0` exit code executes the `then` block.
- **`-s` (Silent)**: Suppresses progress meters and error noise for clean log output.
- **`-f` (Fail fast)**: Forces `curl` to return exit code `22` on HTTP `4xx` or `5xx` error responses (by default, `curl` returns `0` even when receiving a `500 Internal Server Error` page).
- **`-m 5` (Max time)**: Aborts the check after `5` seconds (returning exit code `28`) so a hung server never stalls the script.
- **`-o "$TMP_RESPONSE"`**: Saves the HTTP body to the temporary file instead of printing it to stdout.
- **`exit 0`**: Signals success to cron, `systemd` timers, or monitoring tools.

---

## 5. Self-Healing Remediation (`else ...`)

```bash
else
    EXIT_CODE=\$?
    echo "CRITICAL: Health check failed for \$URL (curl exit code: \(EXIT_CODE). Restarting \)SERVICE_NAME..."
    sudo systemctl restart "\$SERVICE_NAME"
    exit 1
fi
```

- **`EXIT_CODE=$?`**: Captures the exact failure code from `curl` (e.g., `7` = connection refused/service down, `22` = HTTP 4xx/5xx error, `28` = request timeout). *(Commands inside an `if` condition do not trigger `set -e`.)*
- **`sudo systemctl restart "$SERVICE_NAME"`**: Automatically restarts the target service to restore availability.
- **`exit 1`**: Signals failure to external schedulers or alerting systems.

