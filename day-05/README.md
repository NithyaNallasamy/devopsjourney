Day 5: Git Workflows, Branching, PRs & Recovering From Mistakes

Goal: Master daily DevOps team Git workflows—feature branching, merge vs. rebase, resolving merge conflicts cleanly, switching context with stash, safely undoing bad commits (revert vs. reset), and recovering "lost" commits with reflog.

1. Core Git Concepts

Branching & Merge Strategies

In DevOps, main represents the source of truth for production infrastructure and deployments. Engineers work on isolated feature branches (feature/add-vpc) and integrate changes via Pull Requests (PRs).

git merge (Preserves Complete History):

Combines commits from your feature branch into main by creating a new merge commit with two parents.

Pros: Non-destructive; preserves the exact chronological history of divergence and integration.

Cons: Can clutter the commit graph on busy repositories.

git rebase (Creates a Linear History):

Lifts your feature branch commits, updates your base to the latest commit on main, and replays your commits one by one on top of main—generating brand-new commit hashes.

Pros: Clean, straight-line commit history without extra merge commits.

Golden Rule: Never rebase a shared/public branch (like main). Only rebase your private feature branch before opening a PR.

git cherry-pick <commit-hash> (Surgical Commit Copy):

Copies a single specific commit from one branch onto your current branch (e.g., pulling one urgent hotfix from develop onto main).

Undoing Mistakes: git reset vs. git revert

Command

How It Works

History Impact

When to Use It

git reset --soft HEAD~1

Moves branch pointer back 1 commit, keeps edits staged (git add state).

Rewrites local history.

Fixing a typo in the last commit message or adding a forgotten file before pushing.

git reset --mixed HEAD~1 (Default)

Moves branch pointer back 1 commit, unstages edits (keeps them in working tree).

Rewrites local history.

Splitting a large unpushed commit into smaller commits.

git reset --hard HEAD~1

Moves branch pointer back 1 commit and permanently discards working directory edits.

Destructive local rewrite.

Throwing away local unpushed experiments.

git revert <commit-hash>

Calculates the inverse changes of a past commit and creates a brand-new undo commit.

Preserves history; moves forward safely.

Any commit already pushed to a shared branch (main). Safe for teams and provides an audit trail.

Context Switching & Emergency Recovery

git stash (Temporary Clipboard): Saves tracked, uncommitted changes onto a local stack and cleans your working directory so you can switch branches for an urgent hotfix without committing broken work.

git reflog (Safety Net): Records a chronological log of every movement of HEAD on your local machine (commits, checkouts, resets, rebases). Even after a git reset --hard, commits remain recoverable via reflog until Git runs garbage collection (~30–90 days).

2. Hands-On Labs

Lab 1: Trigger & Resolve a Real Merge Conflict

Create a feature branch and commit a line:

git checkout main
git checkout -b feature/day-05-update
echo "## Day 5: Git Workflow (Feature Branch)" >> day-05-conflict.md
git add day-05-conflict.md
git commit -m "docs: add day 5 header from feature branch"


Switch back to main and make a conflicting edit on the same line:

git checkout main
echo "## Day 5: Git Workflow (Main Branch)" >> day-05-conflict.md
git add day-05-conflict.md
git commit -m "docs: add day 5 header from main"


Merge to trigger the conflict:

git merge feature/day-05-update


(Git reports CONFLICT (add/add): Merge conflict in day-05-conflict.md.)

Resolve the conflict markers:
Open day-05-conflict.md and replace the block between <<<<<<< HEAD, =======, and >>>>>>> feature/day-05-update with the clean final line:

## Day 5: Git Workflow & Conflict Resolution


Complete the merge commit and clean up:

git add day-05-conflict.md
git commit -m "chore: resolve merge conflict in day-05-conflict.md"
git branch -d feature/day-05-update
git log --oneline --graph -n 4


Lab 2: Context Switching with git stash

echo "# Temporary WIP note" >> README.md
git status
git stash push -m "wip: temporary readme note"
git status                  # Working tree is now clean
git stash list              # Shows stash@{0}: On main: wip: temporary readme note
git stash pop               # Restores your edit and removes it from the stash stack
git checkout -- README.md   # Clean up the test line


Lab 3: Safe Undo (git reset --soft vs. git revert)

Local unpushed mistake (git reset --soft):

mkdir -p day-05
echo "v1 config" > day-05/app.conf
git add day-05/app.conf
git commit -m "feat: add app config (typo in msg)"

# Undo commit, keep file staged, and fix message
git reset --soft HEAD~1
git status                  # day-05/app.conf stays staged
git commit -m "feat: add day-05 app configuration"


Pushed/shared mistake (git revert):

echo "broken_setting=true" >> day-05/app.conf
git add day-05/app.conf
git commit -m "chore: add broken setting"

# Safely undo by creating a new inverse commit
git revert HEAD --no-edit
git log --oneline -n 3      # Both original and Revert commits exist


Lab 4: Emergency Recovery with git reflog

echo "critical_data=123" > day-05/secret.conf
git add day-05/secret.conf
git commit -m "feat: add critical config"

# Accidentally wipe the commit
git reset --hard HEAD~1
ls day-05/                  # secret.conf is gone

# Recover it using reflog
git reflog -n 5             # Inspect HEAD history to locate the commit hash
git reset --hard HEAD@{1}   # Or substitute the exact commit hash
ls day-05/                  # secret.conf is restored


3. DevOps Interview Q&A

Q1: git revert vs. git reset --hard on Shared Branches

"You accidentally pushed a broken commit to main on a shared production repo. Why should you use git revert instead of git reset --hard HEAD~1 followed by git push --force?"

git revert preserves commit history: It calculates the inverse of the broken commit and creates a brand-new undo commit moving forward. Existing commit hashes never change, teammates pulling main won't hit history conflicts, and the repo maintains a clear audit trail of what broke and when it was fixed.

git reset --hard destroys/rewrites commit history: It moves the branch pointer backward and erases the commit. Running git push --force afterward breaks everyone else's local copy of main and risks overwriting commits teammates pushed in the meantime.

Q2: Keeping a Private Feature Branch Clean & Linear

"You are working on feature/terraform-rds, and a teammate merges an update into main. Which command pulls main's latest changes into your private feature branch while keeping the history clean and linear: git merge main or git rebase main?"

git rebase main: Replays your feature/terraform-rds commits cleanly on top of the latest main commit without adding an extra merge commit, keeping a straight-line history.

Why it's safe: feature/terraform-rds is a private feature branch that no other teammate has pulled yet.

4. Commit & Push

git add day-05/
git commit -m "Day 5: Add Git workflows, merge conflict resolution, recovery labs, and interview Q&A"
git push

