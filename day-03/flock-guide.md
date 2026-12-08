# Preventing Overlapping Jobs with `flock` in Linux

A practical DevOps guide to `flock` (file locking), preventing race conditions in `cron` jobs and automation scripts, and understanding the self-locking file descriptor pattern.

---

## 1. What is `flock` and Why Do We Need It?

**`flock`** (file lock) is a Linux utility that manages advisory locks from shell scripts or the command line. It prevents multiple instances of the same script or scheduled job from running simultaneously.

### The Problem It Solves
If a `cron` job scheduled to run every 5 minutes takes 8 minutes due to high server load, `cron` launches a second overlapping copy. Two instances modifying the same files or database rows at once can cause **data corruption, race conditions, and CPU/disk exhaustion**.

### Why `flock` Beats Manual `.lock` Files (`touch`)
- **Manual `.lock` files fail on crashes:** If a script using `touch /tmp/app.lock` crashes or is killed with `kill -9`, the file stays on disk permanently and blocks all future runs.
- **`flock` uses kernel-level locks:** The Linux kernel binds the lock to the open file descriptor of the running process. The instant a process exits or crashes for *any* reason, the kernel closes its file descriptors and automatically releases the lock.

---

## 2. Two Ways to Use `flock`

### Method A: Command-Line Wrapper (Ideal for `cron`)
Wrap any command directly in your crontab:
```bash
flock -n /tmp/backup.lock /opt/scripts/backup.sh
```
*(Use `-E 0` if you want `cron` to treat skipped duplicate runs as clean exits rather than mailing error alerts: `flock -n -E 0 /tmp/backup.lock /opt/scripts/backup.sh`.)*

### Method B: Self-Locking Script Pattern (Inside Bash Scripts)
Place this pattern at the top of any script so it automatically protects itself regardless of how it is invoked:

```bash
#!/bin/bash
set -euo pipefail

LOCK_FILE="/tmp/devops_job.lock"

# Open file descriptor 200 and attempt a non-blocking exclusive lock (-n)
exec 200>"\$LOCK_FILE"
flock -n 200 || { echo "[BLOCKED] Another instance is already running! Exiting."; exit 1; }

echo "[SUCCESS] Lock acquired by PID \$\$. Running critical task..."
sleep 10
echo "[DONE] Finished."
```

---

## 3. Detailed Line-by-Line Breakdown

```bash
LOCK_FILE="/tmp/devops_job.lock"
exec 200>"\$LOCK_FILE"
flock -n 200 || { echo "[BLOCKED] Another instance of job.sh is already running! Exiting."; exit 1; }
```

### 1. `LOCK_FILE="/tmp/devops_job.lock"`
- Defines the marker file path.
- `flock` does not lock the file by writing text into it; instead, the Linux kernel attaches an advisory lock to the file's **inode** in kernel memory.

### 2. `exec 200>"$LOCK_FILE"`
• 
- 1. Creates /tmp/devops_job.lock if it doesn't exist yet (or opens it if it already exists).
- 2. Keeps it open on FD 200 until the script finishes or crashes. You can actually verify this while job.sh is running by checking ls -l /proc/<PID>/fd/200—you will see a live symlink pointing directly to /tmp/devops_job.lock.
- When `exec` is called with only a redirection operator (`>`) and no command name, it opens a file descriptor that stays open for the **entire lifetime of the current shell process**.
- **Why `200`?** Standard descriptors use `0` (`stdin`), `1` (`stdout`), and `2` (`stderr`). Choosing a high number like `200` avoids colliding with lower descriptors (`3`–`9`) opened by other commands inside the script.
- You can inspect the live descriptor while the script runs via `ls -l /proc/<PID>/fd/200`.

### 3. `flock -n 200 || { echo "[BLOCKED] ..."; exit 1; }`
- **`flock`:** Invokes the locking utility (acquires an **exclusive** lock by default).
- **`-n` (Non-blocking):** Fails immediately with exit code `1` if another process already holds the lock, rather than waiting in a queue.
- **`200`:** Targets open file descriptor `200`.
- **`||` (Logical OR):** Runs the `{ ... }` command group **only if** `flock -n 200` fails.
- **`{ echo "..."; exit 1; }`:** Prints a clear log message and exits the duplicate process cleanly (the semicolon before `}` is required in Bash syntax).

---

## 4. Essential `flock` Flags

| Flag | Long Name | Function | When to Use |
| :--- | :--- | :--- | :--- |
| **`-n`** | `--nonblock` | Fail immediately if lock is already held. | **Most common** for cron jobs and backups to drop duplicate runs. |
| **`-w <sec>`** | `--wait <sec>` | Wait up to `<sec>` seconds for the lock to free. | Deployment scripts where a second deploy should wait briefly for the first to finish. |
| **`-E <code>`** | `--conflict-exit-code` | Custom exit code when `-n` or `-w` fails to get the lock. | Set `-E 0` in cron jobs so skipped runs do not trigger error alerts. |
| **`-x`** | `--exclusive` | Exclusive lock (only 1 holder allowed; default behavior). | Write/modify operations where no overlap is safe. |
| **`-s`** | `--shared` | Shared lock (multiple readers allowed, blocks `-x` writers). | Concurrent read-only jobs that must pause during a write/backup. |
| **`-u`** | `--unlock` | Manually release a lock before script exit. | Releasing a lock early after a critical section finishes. |
