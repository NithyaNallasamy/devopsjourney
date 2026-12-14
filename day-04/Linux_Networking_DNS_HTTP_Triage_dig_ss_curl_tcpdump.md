Day 4: Linux Networking, DNS & HTTP Triage (dig, ss, curl -v, tcpdump)

Goal: Isolate network, DNS, firewall, and application-layer failures rapidly from the CLI by walking the request chain systematically: DNS Resolution -> TCP Socket Connection -> TLS Handshake -> HTTP Request/Response.

1. Core CLI Triage Tools

dig (Domain Information Groper) — Layer: DNS

Queries DNS servers directly to inspect resolved IPs, TTLs, and authoritative nameservers.

Clean IP lookup:

dig +short github.com


Query a specific resolver (bypass local cache/systemd-resolved):

dig @8.8.8.8 github.com


DevOps use case: If default dig fails while dig @8.8.8.8 succeeds, the issue is your local resolver (/etc/resolv.conf, CoreDNS, or VPC DNS).

Trace full delegation path from root servers:

dig +trace api.yourdomain.com


ss (Socket Statistics) — Layer: Local Ports & TCP States

Reads socket data directly from kernel space (modern, faster replacement for netstat).

List all listening sockets with process names and PIDs:

sudo ss -tulnp


-t TCP | -u UDP | -l Listening only | -n Numeric ports | -p Process/PID

Critical Local Address check:

127.0.0.1:8080 -> Bound only to localhost. External traffic will be rejected.

0.0.0.0:8080 or *:8080 -> Listening on all interfaces (accepts external traffic).

Summarize TCP states (spot TIME-WAIT / CLOSE-WAIT leaks):

ss -s


curl -v (Verbose HTTP/TLS Client) — Layer: TLS & HTTP

Inspects the full conversation between client and server, from TCP setup through TLS negotiation and HTTP headers.

curl -vkI https://example.com


-v (Verbose): * connection/TLS info | > outgoing request | < incoming response

-I (HEAD): Fetch headers only without downloading the response body

-k (Insecure): Bypass certificate verification when testing expired or self-signed certs

Reading curl -v line by line:

* Trying <IP>:443... -> DNS succeeded.

* Connected to <host> -> TCP 3-way handshake succeeded (firewall allows port).

* SSL connection using TLSv1.3 -> TLS handshake succeeded.

< HTTP/1.1 502 Bad Gateway -> Network and TLS are healthy; upstream app failed.

tcpdump — Layer: Raw Packets on the Wire

Captures raw packets entering and leaving your network interface when logs and metrics disagree.

sudo tcpdump -i any -nn port 8080


-i any: Listen across all interfaces (eth0, lo, docker0).

-nn: Skip hostname and port name resolution for speed and clarity.

Essential TCP Flags:

[S] (SYN): Outbound connection request.

[S.] (SYN-ACK): Remote server accepted the connection.

[R] (RST): Remote server actively rejected the connection.

[F] (FIN): Clean connection close.


2. Quick Triage Decision Table

|         Symptom         |       Tool to Run First      |                           What You Are Looking For                           |
|:-----------------------:|:----------------------------:|:----------------------------------------------------------------------------:|
| Could not resolve host  | dig +short <host>            | Missing DNS record, wrong /etc/resolv.conf, or CoreDNS failure.              |
| Connection refused      | sudo ss -tulnp (on target)   | Service not running, wrong port, or bound to 127.0.0.1 instead of 0.0.0.0.   |
| Connection timed out    | tcpdump -i any -nn host <ip> | Outbound [S] with no reply -> firewall/Security Group drop or missing route. |
| SSL certificate problem | curl -v <url>                | Expired cert, wrong hostname (SAN), or missing intermediate CA chain.        |
| Slow API response       | curl -w timing format        | Isolating delay to DNS lookup, TLS handshake, or backend TTFB.               |

3. Hands-On Lab: net_diagnose.sh

Step 1: Complete Diagnostic Script (Includes Section 4 ss Audit)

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


Step 2: Run & Verify Live with tcpdump

# Make executable and run (optional 3rd argument checks a local listening port)
chmod +x net_diagnose.sh
./net_diagnose.sh cloudflare.com 443 22

# In a separate terminal, watch DNS (UDP 53) and TCP SYN handshakes live
sudo tcpdump -i any -nn 'port 53 or (tcp[tcpflags] & tcp-syn != 0)' -c 10

# Commit to GitHub
git add .
git commit -m "Day 4: Add networking triage script, tcpdump workflow, and DNS/HTTP notes"
git push

4. DevOps Interview Check-In & Troubleshooting Scenario

Core Question

"A microservice reports Connection refused when calling payment-service:8080, while a call to billing-service:8080 hangs for 30 seconds and 
throws Connection timed out. What is the exact network-level difference between those two errors, and where do you look first for each?"

Production Answer

Connection refused (RST): Outbound TCP [S] (SYN) packets reached the destination host (no firewall dropped them), and the kernel immediately
replied with [R] (RST) because nothing is listening on that port/interface.

Where to look first: Run sudo ss -tulnp on the target host to check if the service is down, listening on the wrong port, or bound only to 127.0.0.1 instead of 0.0.0.0.

Connection timed out (Silent Drop): Outbound TCP [S] (SYN) packets received no response at all, so the client retried until the timeout expired.

Where to look first: Cloud Security Groups, NACLs, iptables/nftables, or VPC routing tables.

Real-World Incident Walkthrough

Scenario: A Node.js API container is deployed on an Ubuntu VM listening on port 8080.

curl -I http://localhost:8080/health on the VM returns HTTP/1.1 200 OK.

curl -I http://<VM-PUBLIC-IP>:8080/health from your laptop hangs 30s (Connection timed out).

After opening port 8080 in the cloud firewall, your laptop fails immediately with Connection refused.

Diagnosis & Resolution:

Why the error changed: Opening the firewall allowed your laptop's SYN packets to reach the VM instead of being silently dropped (Connection timed out). 
Because the app was only bound to loopback (127.0.0.1:8080), the VM kernel immediately rejected external packets with a TCP RST (Connection refused).

Verification command on the VM:

sudo ss -tulnp | grep 8080


(Shows 127.0.0.1:8080 under Local Address:Port.)

Fix: Reconfigure the Node.js app (or container port binding) to listen on 0.0.0.0:8080 instead of 127.0.0.1:8080, 
restart the service, and confirm 0.0.0.0:8080 or *:8080 appears in sudo ss -tulnp | grep 8080.
