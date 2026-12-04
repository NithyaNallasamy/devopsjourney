Day 1: Environment Setup & Your First DevOps Repo
Your goal today is to establish your workspace, set up version control properly, and take a baseline snapshot of where you stand.

|         Time Block        |                                                   Task                                                  |                                                             Deliverable / Outcome                                                            |
|:-------------------------:|:-------------------------------------------------------------------------------------------------------:|:--------------------------------------------------------------------------------------------------------------------------------------------:|
| 30 mins                   | Set up your Linux environment                                                                           | Install Ubuntu via WSL2 (if on Windows), use your native terminal (if on macOS/Linux), or spin up a free-tier Ubuntu VM on AWS/VirtualBox.   |
| 30 mins                   | Configure Git & GitHub                                                                                  | Generate an SSH key (ssh-keygen -t ed25519), add it to GitHub, and configure your global user.name and user.email.                           |
| 30 mins                   | Create your "90-Day DevOps" Repo                                                                        | Create a public GitHub repository named 90-days-of-devops. Add a README.md outlining your 90-day goal and a day-01/ folder.                  |
| 30 mins                   | First Bash Script & Commit                                                                              | Write a simple system_info.sh script that outputs your OS version, uptime, disk space (df -h), and free memory (free -m). Push it to GitHub. |
| redis-data (Named Volume) | Flushes data to disk so page_visits count survives even if docker compose down destroys the containers. | State Persistence                                                                                                                           


Day 1 Starter Script (day-01/system_info.sh)
