# Git and GitHub on Cannon

Working with `git` and `gh` on the cluster is one of the highest-value
things Claude can do for a Cannon user — most users only do this on
their laptop, but the cluster gives you `gh pr checkout` to test in
the actual production environment, plus disconnect-resilient long
review sessions.

## One-time setup

```bash
module load gh                           # GitHub CLI
gh auth login                            # browser-based OAuth (pick HTTPS)
```

If you're on a headless session and `gh auth login` can't open a
browser:

1. Generate a Personal Access Token at github.com → Settings →
   Developer settings → Tokens (classic) with `repo`, `read:org`,
   `workflow` scopes.
2. `echo "ghp_xxxxx" | gh auth login --with-token`

For SSH push (preferred if you push often):

```bash
ssh-keygen -t ed25519                                     # accept defaults
cat ~/.ssh/id_ed25519.pub                                 # paste into GitHub → SSH keys
ssh -T git@github.com                                     # verify
```

Then identify yourself:

```bash
git config --global user.name  "Your Name"
git config --global user.email "you@..."
```

## Patterns that work especially well on the cluster

### `gh pr checkout <N>` for review in real environment

```bash
gh pr checkout 142
salloc -p test -c 4 --mem=16G -t 2:00:00
# ... run the PR's tests where they'd actually run ...
```

This is materially closer to "does this work in production?" than
running the PR locally on a laptop. For data-pipeline / scientific-
computing PRs especially, the cluster catches things laptops miss.

### Long review loops via tmux or OOD

If you'll be iterating with Claude on a large PR over hours
(read → comment → request changes → push → re-test), put the whole
session inside `tmux` or an OOD Remote Desktop. SSH disconnect won't
break it.

### Bulk issue triage

`gh issue list --json number,title,labels,createdAt --limit 200 | jq ...`
beats clicking through the web UI. Claude is fluent at composing
these queries.

## What requires explicit user authorization

These actions are destructive or visible to others; pause and confirm
before doing any of them:

- `git push` to `main`/`master` (and *never* force-push to those)
- `git push --force` / `git push --force-with-lease` (force-with-lease
  is safer but still rewrites the remote)
- `git rebase -i` / `git commit --amend` after the commit has been
  pushed
- `git reset --hard`, `git checkout -- .`, `git restore --staged .`,
  `git clean -fd`
- `gh pr close`, `gh issue close` — affect other people's work
- `gh repo delete` — irreversible

Asking for confirmation costs ~5 seconds; an unwanted force-push can
cost a teammate hours.

## What's safe to do without confirmation

- `git status`, `git diff`, `git log`, `git show`
- `git add`, `git commit` (creating a new commit; never amending pushed)
- `git fetch`, `git pull --ff-only`
- `gh pr view`, `gh pr diff`, `gh pr checks`, `gh pr comments`
- `gh issue view`, `gh issue list`

## Commit message style

Always run `git log` first to see the repo's existing style. Match it.
Common conventions:

- **Conventional commits**: `feat(auth): add JWT refresh flow`
- **Bullet point form**: starts with a present-tense verb, no period.
- **Project-specific** prefixes (`[BUG]`, `[ENH]`, etc.) — match what
  exists.

Pre-commit hooks may rewrite or reject your commit. **Don't**
`--no-verify` unless explicitly authorized — fix the issue and create
a new commit.

## Hook failures

If a pre-commit hook fails, the commit *did not happen*. So
`--amend`-ing afterward modifies the *previous* commit (potentially
losing other people's work). Instead:

1. See the hook's error
2. Fix the underlying issue
3. `git add` the fix
4. `git commit` (a new commit, not `--amend`)

## Pull request workflow

```bash
# After committing your changes on a branch
git push -u origin <branch>

gh pr create --title "<title>" --body "$(cat <<'EOF'
## Summary
- bullet 1
- bullet 2

## Test plan
- [ ] check 1
- [ ] check 2
EOF
)"
```

Always pass the body via heredoc to preserve formatting. Use a tight
title (<70 chars), put detail in the body.

## Cluster-specific extras

- **Clone repos to `~/`**, not to `/n/holylfs06/...` — small repos
  fit fine in your home tier and avoid lab quota pressure.
- **Pre-commit hooks on Lustre** can be slow because of metadata-op
  overhead. If a repo is unbearable, move it to `~/` or to a faster
  tier (`/n/holylabs/...`).
- **`gh repo clone <repo>`** gives you the same as `git clone` plus
  sets up the remote correctly for `gh` commands.
