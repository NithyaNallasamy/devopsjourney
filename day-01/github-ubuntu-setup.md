# GitHub Setup on Ubuntu & Daily Workflow Guide

A complete reference for configuring Git, setting up passwordless SSH authentication with GitHub on Ubuntu, and managing daily subfolders in the `devopsjourney` repository.

---

## 1. One-Time Machine & SSH Setup

### Install Git and Configure Identity
```bash
sudo apt update && sudo apt install git -y
git config --global user.name "NithyaNallasamy"
git config --global user.email "your-github-email@example.com"
git config --global init.defaultBranch main
```

### Generate and Add SSH Key
1. Generate a new Ed25519 SSH key pair (press **Enter** to accept default path and empty passphrase):
   ```bash
   ssh-keygen -t ed25519 -C "your-github-email@example.com"
   ```
2. Start the SSH agent and load your private key:
   ```bash
   eval "\$(ssh-agent -s)"
   ssh-add ~/.ssh/id_ed25519
   ```
3. Copy your public key to clipboard:
   ```bash
   cat ~/.ssh/id_ed25519.pub
   ```
4. Add the public key in **GitHub Settings → SSH and GPG keys → New SSH key**.
5. Test the connection:
   ```bash
   ssh -T git@github.com
   ```
   *Expected output:* `Hi NithyaNallasamy! You've successfully authenticated, but GitHub does not provide shell access.`

---

## 2. Connect Local `~/devopsjourney` Folder (Run Once)

Assuming an empty repository named `devopsjourney` already exists on GitHub:

```bash
cd ~/devopsjourney
git init
git branch -M main
git remote add origin git@github.com:NithyaNallasamy/devopsjourney.git
```

Verify that the remote uses the SSH format (`git@github.com:`):
```bash
git remote -v
```

---

## 3. Daily Subfolder Workflow

### First Push (`day-01`)
```bash
cd ~/devopsjourney
mkdir day-01
# Add at least one file inside day-01 (e.g., notes.md)
git add .
git commit -m "Day 01: Git and GitHub SSH setup on Ubuntu"
git push -u origin main
```

### Everyday Routine (`day-02` and onward)
```bash
cd ~/devopsjourney
mkdir day-02
# Add today's files inside day-02
git add .
git commit -m "Day 02: Summary of today's topics"
git push
```

---

## Key Rules to Remember
- **Zero-pad folder names** (`day-01`, `day-02`, ..., `day-10`) so GitHub sorts them chronologically.
- **Keep only one `.git` directory** in the root `~/devopsjourney` folder; never run `git init` inside daily subfolders.
- **No empty folders:** Git only tracks files, so include at least one file inside every new folder before committing.

