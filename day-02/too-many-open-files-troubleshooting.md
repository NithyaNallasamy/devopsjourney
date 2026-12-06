# Troubleshooting "Too Many Open Files" (`EMFILE` / `ENFILE`) in Linux

A practical DevOps runbook for diagnosing and fixing file descriptor exhaustion on Linux servers when disk space (`df -h`) and RAM (`free -m`) are healthy.

---

## 1. Root Cause

In Linux, **"everything is a file"**—including network sockets, database connections, pipes, and regular files on disk. Every open resource consumes one **file descriptor (FD)**.

By default, Linux restricts each process to **1,024 open file descriptors** (`ulimit -n`). High-concurrency applications (web servers, reverse proxies, APIs, databases) easily exceed 1,024 active sockets, triggering `Too many open files` errors even when plenty of CPU, RAM, and disk space remain.

---

## 2. Step-by-Step Verification

### A. Check the Failing Process Limit & Active FD Count
1. **Find the Process ID (PID):**
   ```bash
   pgrep -f <app-name>
   ```

2. **Inspect the live Soft and Hard limits enforced on that PID:**
   ```bash
   cat /proc/<PID>/limits | grep "Max open files"
   ```

3. **Count how many file descriptors the process currently has open:**
   ```bash
   ls -1 /proc/<PID>/fd | wc -l
   ```
   *(Compare this active count against the **Soft Limit** from step 2.)*

4. **Inspect what the process is keeping open** *(optional, useful for spotting leaked sockets)*:
   ```bash
   lsof -p <PID>
   ```

### B. Check System-Wide Kernel File Handle Usage
Verify whether the entire OS kernel has hit its global file handle limit:
```bash
cat /proc/sys/fs/file-nr
```
- **Output format:** `<allocated_handles>  <unused_handles>  <system_max>`
- If `<allocated_handles>` is far below `<system_max>`, the bottleneck is strictly a **per-process/service limit**, not a kernel-wide limit.

---

## 3. Permanent Fixes

Choose the fix that matches how the application is launched in production.

### Case A: Application Runs as a `systemd` Service *(Most Common)*
`systemd` services **ignore** `/etc/security/limits.conf`. You must configure `LimitNOFILE` directly in the service unit.

1. **Create a drop-in override** (prevents package updates from overwriting your change):
   ```bash
   sudo systemctl edit <service-name>
   ```

2. **Add `LimitNOFILE` inside the editor:**
   ```ini
   [Service]
   LimitNOFILE=65535
   ```

3. **Reload `systemd` and restart the service:**
   ```bash
   sudo systemctl daemon-reload
   sudo systemctl restart <service-name>
   ```

4. **Verify the new limit on the running process:**
   ```bash
   cat /proc/$(pgrep -f <service-name> | head -n1)/limits | grep "Max open files"
   ```

---

### Case B: Application Runs via Interactive Shell / SSH Session
If the application is started manually from a user shell:

1. **Edit `/etc/security/limits.conf`:**
   ```bash
   sudo nano /etc/security/limits.conf
   ```

2. **Add Soft and Hard `nofile` limits for the user:**
   ```text
   <username> soft nofile 65535
   <username> hard nofile 65535
   ```

3. **Log out and log back in** for the new session limits to apply, then verify with:
   ```bash
   ulimit -n
   ```

---

### Case C: System-Wide Kernel Limit (`fs.file-max`) Is Exhausted
If `cat /proc/sys/fs/file-nr` shows allocated handles approaching `system_max`:

```bash
echo "fs.file-max = 2097152" | sudo tee -a /etc/sysctl.conf
sudo sysctl -p
```

---

## 4. Rule Out Application File Descriptor Leaks

Raising `LimitNOFILE` to `65535` resolves legitimate high-traffic concurrency bottlenecks. However, monitor `ls -1 /proc/<PID>/fd | wc -l` over time:
- **Healthy behavior:** FD count rises during traffic spikes and drops back down when connections close.
- **Resource leak:** FD count climbs continuously and never drops even when idle—indicating the application code is opening files, sockets, or DB connections without closing them properly.

