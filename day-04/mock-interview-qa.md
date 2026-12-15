## Days 1–4 Mock Interview Q&A: Linux, Defensive Bash & Networking Triage

A rapid-fire screening review blending Day 4 (DNS, HTTP/TLS, Packet Capture) with Days 1–3 (Logs, Defensive Scripting, Process Triage).

### Question 1: DNS Resolution (`dig`)

**Prompt:** A developer updates the DNS `A` record for `api.company.com`, and everyone outside the office sees the new IP, but your production Ubuntu server 
keeps resolving the old IP. Which exact `dig` command proves whether it's a local resolver cache issue versus a public DNS propagation issue?

**Concise Screening Answer**

Compare the server's default resolver against an external public resolver using the `@` flag:

```bash
# 1. Query the server's configured local resolver
dig +short api.company.com

# 2. Query Google's public DNS directly (note the '@' prefix)
dig @8.8.8.8 +short api.company.com
```

**Diagnosis:** If the first command returns the old IP while `@8.8.8.8` returns the new IP, public propagation has already succeeded and the issue is isolated to 
the local resolver cache (`systemd-resolved`, `/etc/resolv.conf`, or CoreDNS).

### Question 2: HTTP & TLS Triage (`curl`)

**Prompt:** When you run `curl -v https://internal-app.company.com`, it connects over TCP and finishes the TLS handshake, but immediately prints `SSL certificate problem: certificate has expired` and stops. 
How do you temporarily bypass that check in `curl` just to verify whether the backend app itself returns HTTP `200`?

**Concise Screening Answer**

Use the `-k` (`--insecure`) flag (not `-s`, which only silences progress bars/errors without bypassing TLS verification):

```bash
curl -vkI https://internal-app.company.com
```

- `-v`: Verbose connection and TLS handshake details.
- `-k`: Temporarily bypasses SSL/TLS certificate validation to confirm whether the backend application responds with `HTTP/1.1 200 OK`.
- `-I`: Fetches response headers only without downloading the payload.

**Security Note:** Use `-k` strictly for interactive triage—never leave it in automated health checks or production scripts.

### Question 3: Live Packet Capture (`tcpdump`)

**Prompt:** You run `sudo tcpdump -i any -nn host 10.0.1.50 and port 5432` while triggering an app request. You see repeated `[S]` (`SYN`) 
packets leaving your server, with no `[S.]` (`SYN-ACK`) or `[R]` (`RST`) coming back. What is the most likely root cause?

**Concise Screening Answer**

**Silent packet drop in transit.**

Repeated outbound `[S]` packets with zero reply indicate that a firewall, AWS Security Group, NACL, `iptables`/`nftables` rule, or missing network route is dropping traffic on port `5432` before it reaches PostgreSQL.

**Key Contrast:** If the packets reached the target host and the port was closed or bound only to `127.0.0.1`, the remote kernel would immediately reply with a `[R]` (`RST`) packet (`Connection refused`), rather than silence.

### Question 4: Cross-Concept Pipeline Safety (`set -euo pipefail`)

**Prompt:** Your `service_watchdog.sh` script uses `set -euo pipefail` and runs `curl -s http://localhost:8080/health | grep "OK"`. If `localhost:8080` is down (connection refused), what happens to the pipeline—and why does `pipefail` matter here?

**Concise Screening Answer**

- **What happens:** `curl` fails with exit code `7` (`Connection refused`), `grep "OK"` receives empty input and exits with `1`, and `set -e` immediately aborts the script.
- **Why `pipefail` is critical:** By default, Bash evaluates a pipeline's exit status based only on the final command. If `grep "OK"` were replaced with a command that succeeds on empty input (such as `tee /tmp/health.log`, `awk`, or `jq`), Bash without `pipefail` would see exit code `0` and falsely report a healthy service. `set -o pipefail` guarantees the pipeline propagates `curl`'s non-zero failure code regardless of what sits downstream.

