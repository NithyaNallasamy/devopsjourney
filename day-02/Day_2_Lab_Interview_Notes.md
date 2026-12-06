Day 2: Production Log Triage & Text Processing (grep, awk, sed, journalctl)

Goal: Transition from manual server checks to rapid, CLI-driven production log triage and bottleneck identification using core Linux text-processing utilities.

1. Quick Command Reference

grep -E: Search logs using extended regular expressions (e.g., grep -E "50[0-4]" access.log).

awk: Extract specific columns, filter by numeric thresholds, and format structured output.

sed: Perform inline stream transformations or redact sensitive fields (e.g., tokens, IPs).

journalctl: Query systemd service logs with time and unit filters (e.g., journalctl -u nginx --since "1 hour ago" -p err).

Kernel & Resource Triage:

Failed units: systemctl --failed

OOM-killer events: dmesg -T | grep -i oom

Open file descriptor limits: ulimit -n

2. Hands-On Lab: Automated Nginx Access Log Analyzer

Step 1: Generate Sample Production Traffic (access.log)

cat << 'EOF' > access.log
192.168.1.10 - - [04/Dec/2026:10:01:12 +0000] "GET /api/v1/users HTTP/1.1" 200 512
10.0.0.45 - - [04/Dec/2026:10:01:15 +0000] "POST /api/v1/login HTTP/1.1" 401 128
192.168.1.10 - - [04/Dec/2026:10:01:18 +0000] "GET /api/v1/orders HTTP/1.1" 502 256
172.16.0.5 - - [04/Dec/2026:10:01:22 +0000] "GET /health HTTP/1.1" 200 64
10.0.0.45 - - [04/Dec/2026:10:01:25 +0000] "POST /api/v1/login HTTP/1.1" 401 128
10.0.0.45 - - [04/Dec/2026:10:01:29 +0000] "POST /api/v1/login HTTP/1.1" 401 128
192.168.1.10 - - [04/Dec/2026:10:01:35 +0000] "POST /api/v1/checkout HTTP/1.1" 504 0
EOF


Step 2: Complete Log Analyzer Script (log_analyzer.sh)

This script calculates total traffic, breaks down HTTP status codes, identifies top requesting IPs, isolates 5xx server errors, and alerts on potential brute-force login attempts (> 2 HTTP 401 responses on /api/v1/login).

#!/bin/bash

LOG_FILE="${1:-access.log}"

if [[ ! -f "$LOG_FILE" ]]; then
    echo "Error: Log file $LOG_FILE not found."
    exit 1
fi

echo "=== Production Log Triage Report: $LOG_FILE ==="
echo "Total Requests: $(wc -l < "$LOG_FILE")"

echo -e "\n--- HTTP Status Code Breakdown ---"
awk '{print $9}' "$LOG_FILE" | sort | uniq -c | sort -rn

echo -e "\n--- Top 3 Requesting IPs ---"
awk '{print $1}' "$LOG_FILE" | sort | uniq -c | sort -rn | head -n 3

echo -e "\n--- Critical 5xx Errors (Client IP, Endpoint, Status) ---"
awk '$9 ~ /^5/ {print $1, $7, $9}' "$LOG_FILE"

echo -e "\n--- Brute-Force Login Alerts (> 2 Failed Attempts) ---"
awk '$7 ~ /^\/api\/v1\/login/ && $9 == "401" {print $1}' "$LOG_FILE" \
    | sort \
    | uniq -c \
    | awk '$1 > 2 {print "ALERT: IP " $2 " had " $1 " failed login attempts"}'


Production Edge-Case Note: Using regex matching ($7 ~ /^\/api\/v1\/login/) instead of exact string equality ($7 == "/api/v1/login") ensures failed login attempts are still caught even if query parameters (e.g., /api/v1/login?redirect=/dashboard) are appended to the URL.

Step 3: Run & Commit

chmod +x log_analyzer.sh
./log_analyzer.sh access.log
git add .
git commit -m "Day 2: Add production log analyzer script and troubleshooting notes"
git push


3. DevOps Interview Check-In

Question

"A developer says their application is throwing 'Too many open files' (EMFILE) errors on Linux, even though df -h shows plenty of disk space and free -m shows plenty of available RAM. How do you verify and resolve this?"

Production Answer

Root Cause:
In Linux, every open network socket, file, or pipe consumes a file descriptor (fd). Disk space and RAM are unrelated to kernel and per-process file descriptor limits. When an app handles high concurrency without closing connections properly—or hits the default 1024 soft limit—new sockets fail with EMFILE.

How to Verify:

Inspect the active limits for the running process:

cat /proc/<PID>/limits | grep "Max open files"


Count how many file descriptors the process currently has open:

ls -1 /proc/<PID>/fd | wc -l


How to Fix:

For systemd services (most common in production):
Override the unit configuration (systemctl edit <service-name>) and increase LimitNOFILE:

[Service]
LimitNOFILE=65536


Then reload and restart:

sudo systemctl daemon-reload
sudo systemctl restart <service-name>


For interactive user sessions (PAM):
Add persistent soft and hard limits in /etc/security/limits.conf:

* soft nofile 65536
* hard nofile 65536

