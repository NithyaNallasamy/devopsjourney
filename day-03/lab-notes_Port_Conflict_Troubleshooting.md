# Lab Notes: Port Conflict Troubleshooting (`Address already in use`)

**Date:** December 8, 2026  
**Topic:** Diagnosing and resolving port conflicts using `ss`, `lsof`, and `ps`

---

## 1. Lab Objective
Simulate a real-world `OSError: [Errno 98] Address already in use` deployment failure, trace the blocking process without knowing its Process ID (PID) beforehand, inspect its full command line, and safely free the port.

---

## 2. Step-by-Step Lab Execution

### Step 1: Start a Background Service on Port `8090`
Launched a hidden Python HTTP server running detached in the background:
```bash
nohup python3 -m http.server 8090 > /dev/null 2>&1 &
```

### Step 2: Reproduce the Port Conflict
Attempted to start a second service on port `8090`:
```bash
python3 -m http.server 8090
```
**Observed Error:**
```text
OSError: [Errno 98] Address already in use
```

---

## 3. Investigation & Diagnosis

### A. Identify Listening Socket & PID (`ss`)
```bash
sudo ss -tulnp | grep :8090
```
- **Flags used:** `-t` (TCP), `-u` (UDP), `-l` (Listening), `-n` (Numeric ports), `-p` (Process/PID).
- **Finding:** Confirmed `0.0.0.0:8090` was bound by `python3` and extracted its `<PID>` from `users:(("python3",pid=<PID>,fd=3))`.

### B. Cross-Verify Owner & File Descriptor (`lsof`)
```bash
sudo lsof -i :8090
```
- **Finding:** Confirmed the process owner (`USER`), open network file descriptor (`FD`), and `*:8090 (LISTEN)` state.

### C. Inspect Full Startup Command (`ps`)
```bash
ps -fp \$(sudo lsof -t -i :8090)
```
- **Finding:** Verified the exact command line (`/usr/bin/python3 -m http.server 8090`) and parent process (`PPID`) before terminating it.

---

## 4. Resolution & Verification

1. **Gracefully terminate the blocking process (`SIGTERM`):**
   ```bash
   kill \$(sudo lsof -t -i :8090)
   ```

2. **Verify port `8090` is free:**
   ```bash
   sudo ss -tulnp | grep :8090
   # Returned empty output, confirming port 8090 is clear
   ```

3. **Confirm new service starts cleanly:**
   ```bash
   python3 -m http.server 8090
   # Output: Serving HTTP on 0.0.0.0 port 8090 ...
   ```

---

## 5. Key Takeaways
- **`ss -tulnp`** is the fastest way to check all listening ports and find owning PIDs.
- **Never kill a PID blindly:** Always run **`ps -fp <PID>`** first to confirm whether the process is a stale test server or a critical production service.
- **Prefer `kill <PID>` (`SIGTERM`)** over `kill -9 <PID>` (`SIGKILL`) so applications can close connections and clean up files gracefully.
