# Bash `set` Builtin Commands & Defensive Shell Scripting

A complete DevOps guide to Bash shell options (`set`), strict mode (`set -euo pipefail`), debugging flags, and positional parameter manipulation.

---

## 1. Overview & Toggling Rules

The `set` builtin modifies internal Bash behaviors during script execution:
- **Turn ON an option:** Use a minus sign (`set -x` or `set -o xtrace`).
- **Turn OFF an option:** Use a plus sign (`set +x` or `set +o xtrace`).
- **Inspect all current options:** Run `set -o`.

---

## 2. The "Big Three" (Bash Strict Mode: `set -euo pipefail`)

Essential flags placed at the top of production scripts to prevent silent failures.

| Flag | Long Name | Function | Real-World Bug Prevented |
| :--- | :--- | :--- | :--- |
| **`set -e`** | `set -o errexit` | Stops script immediately if any unhandled command returns a non-zero exit code. | Prevents `rm -rf *` from running in the wrong directory if `cd` fails. |
| **`set -u`** | `set -o nounset` | Treats unset/undefined variables as errors and exits immediately. | Prevents `rm -rf /$UNSET_VAR` from expanding to `rm -rf /`. |
| **`set -o pipefail`** | *(none)* | Fails a pipeline (`cmd1 \| cmd2`) if **any** command in the chain fails, not just the last. | Prevents `pg_dump db \| gzip > backup.gz` from reporting success when `pg_dump` crashes. |

---

## 3. Debugging & Syntax Validation Flags

| Flag | Long Name | Function | When to Use |
| :--- | :--- | :--- | :--- |
| **`set -x`** | `set -o xtrace` | Prints every command and its expanded variables (prefixed with `+`) before executing it. | Tracing exact variable values and execution flow during troubleshooting. |
| **`set -v`** | `set -o verbose` | Prints each shell input line **exactly as written** (before expansion) as it is read. | Comparing raw script lines against terminal output. |
| **`set -n`** | `set -o noexec` | Checks script syntax without executing any commands. | Safe dry-run syntax validation (`bash -n script.sh`). |

---

## 4. File Protection & Globbing Flags

| Flag | Long Name | Function | Practical Example |
| :--- | :--- | :--- | :--- |
| **`set -C`** | `set -o noclobber` | Prevents `>` from overwriting an existing file. | `echo "data" > config.ini` fails instead of wiping the file (`>|` forces overwrite). |
| **`set -f`** | `set -o noglob` | Disables filename wildcard expansion (`*`, `?`, `[]`). | Passing literal `*` characters to SQL queries, `grep`, or `find`. |

---

## 5. Positional Parameter Manipulation (`set --`)

`set --` overwrites positional arguments (`$1`, `$2`, `$3`, ...) in the current shell or script:

```bash
set -- "server-01" "10.0.1.15" "production"
echo "Host: \$1, IP: \$2, Env: \$3 (Total args: \$#)"
```
