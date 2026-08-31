# Git and GitHub on Cannon and FASSE

Working with `git` and `gh` on the cluster is one of the highest-value
things Claude can do for a cluster user — most users only do this on
their laptop, but the cluster gives you `gh pr checkout` to test in
the actual production environment, plus disconnect-resilient long
review sessions. `git` itself needs no `module load` on either
cluster — it's on every login and compute node by default.

## Claude Code sandbox gotcha (read this first)

Claude Code's Bash tool sandboxes `~/.ssh` by default — reads are
denied and writes don't persist across separate tool calls, even when
the sandbox is explicitly disabled for one call (each call appears to
get its own ephemeral view of `~/.ssh`). In practice this means
**SSH-based git auth (push/pull/fetch over `git@github.com:...`,
`ssh -T git@github.com`, etc.) usually cannot be made to work from
inside a Claude Code session**, regardless of approving
sandbox-bypass prompts. This is on top of (not a substitute for) the
Approval Gate that already requires confirmation before any
`ssh`/`scp`/push — even once you confirm, the sandbox may still block
the underlying key access.

What actually works:
- **Local git operations** (`status`, `diff`, `log`, `add`, `commit`,
  `branch`, `checkout`, `merge`) never touch `~/.ssh` and are
  unaffected — do all of this from Claude Code freely.
- **For push/PR/fetch against a private or write-protected repo**,
  either (a) switch the remote to HTTPS with a personal access token
  (PAT) — see below, which doesn't touch `~/.ssh` — or (b) have the
  human run the SSH-authenticated step themselves, outside Claude
  Code, and tell the agent when it's done (this is what worked in
  practice: Claude Code committed locally on a branch, the human
  pushed/merged via the GitHub web UI).
- This isn't a Cannon-vs-FASSE distinction — it applies to Claude
  Code sessions on either cluster. It compounds with the fact that
  FASSE disallows SSH to GitHub entirely anyway (see below), so HTTPS
  + PAT is the one approach that works everywhere, for both humans
  and agents.

## One-time setup

Cannon and FASSE have different constraints here — pick the section
that matches where the session is running (`hostname`; see the
account's `CLAUDE.md` FASSE check).

### Cannon: SSH is the recommended protocol

```bash
ssh-keygen -t ed25519                    # accept defaults; no need to add to ssh-agent
cat ~/.ssh/id_ed25519.pub                # paste into GitHub → Settings → SSH keys
ssh -T git@github.com                    # verify
```

```bash
git clone git@github.com:<owner>/<repo>.git
# converting an existing HTTPS clone to SSH:
git remote set-url origin git@github.com:<owner>/<repo>.git
git remote -v                            # confirm
```

For the `gh` CLI specifically (browser-based OAuth):

```bash
module load gh
gh auth login
```

If a headless session can't open a browser: generate a Personal
Access Token at github.com → Settings → Developer settings → Tokens
(classic) with `repo`, `read:org`, `workflow` scopes, then
`echo "ghp_xxxxx" | gh auth login --with-token`.

### FASSE: SSH is unavailable — use HTTPS with a PAT

Per FASRC's docs (https://docs.rc.fas.harvard.edu/kb/git-and-github/),
**FASSE does not allow the SSH protocol** for git. Use HTTPS with a
GitHub personal access token instead:

1. Create a fine-grained PAT with at least Read (or Read and write)
   access to repository "Contents" (a classic token works too if the
   remote doesn't support fine-grained tokens).
2. Clone or repoint the remote with the token embedded:
   ```bash
   git clone https://<username>:<PAT>@github.com/<owner>/<repo>.git
   # or, for an existing clone:
   git remote set-url origin https://<username>:<PAT>@github.com/<owner>/<repo>.git
   ```
3. **Keep the repo somewhere private** (e.g. `$HOME`, not a
   group-readable path) — the PAT is stored in plaintext in
   `.git/config` once embedded in the remote URL this way. Treat it
   like any other credential per the account's `CLAUDE.md` Security
   Rules; don't let it end up in a shared log, job script, or a repo
   that gets committed/pushed.

If GitHub/GitLab/other external repos are unreachable from FASSE, set
the FASSE proxy (https://docs.rc.fas.harvard.edu/kb/proxy-settings/):

```bash
export http_proxy=http://rcproxy.rc.fas.harvard.edu:3128
export https_proxy=http://rcproxy.rc.fas.harvard.edu:3128
```

Add these to `~/.bashrc` for a persistent setup. **Never set this
proxy on Cannon** — it breaks Cannon's internet access, which doesn't
need a proxy in the first place.

Then identify yourself (either cluster):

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
cost a teammate hours. Remember that even after confirmation, the
Claude Code sandbox gotcha above may mean the push has to happen
outside the session anyway.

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
- **On FASSE**, `gh` itself still needs GitHub reachability — if
  `gh auth login`/`gh` commands fail to reach github.com, set the
  FASSE proxy above before assuming it's an auth problem.
