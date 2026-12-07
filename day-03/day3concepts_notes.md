Day 3: Defensive Bash Scripting (Exit Codes, Traps & Automated Health Checks)
| Time Block | Focus Area                 | Practical Action                                                                                                                                              |
|------------|----------------------------|---------------------------------------------------------------------------------------------------------------------------------------------------------------|
| 30 mins    | Strict Mode & Signal Traps | Review set -euo pipefail, exit codes ($?), trap for cleanup on EXIT/SIGINT, and lockfiles (flock) to prevent overlapping cron runs.                           |
| 50 mins    | Build service_watchdog.sh  | Write a production-grade script (day-03/service_watchdog.sh) that probes a web endpoint, restarts a failed service safely, and cleans up temp files via trap. |
| 25 mins    | Failure & Lock Testing     | Simulate a hung endpoint, verify the script exits with proper status codes, and test concurrent execution blocking.                                           |
| 15 mins    | Document & Push to GitHub  | Commit day-03/service_watchdog.sh and day-03/README.md to your 90-days-of-devops repo.                                                                        |






