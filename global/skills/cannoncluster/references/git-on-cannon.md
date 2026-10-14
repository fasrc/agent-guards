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

### Cannon: SSH is available for a human's own interactive use

Cannon supports SSH-based git auth and the GitHub CLI (`gh auth
login`) for a human working interactively outside a Claude Code
session. But per the sandbox gotcha above, **Claude Code sessions
cannot use SSH reliably regardless of cluster**, and `gh auth login`'s
browser-based flow doesn't work headlessly either — for anything
Claude does in a session, skip straight to HTTPS+PAT: see
[`claude-code-github-pat-setup.md`](claude-code-github-pat-setup.md),
the canonical setup for this account (its "Alternatives" section also
covers the full SSH/`gh` setup and troubleshooting for your own
interactive use, if you want it).

### FASSE: SSH is unavailable — use HTTPS with a PAT

Per FASRC's docs (https://docs.rc.fas.harvard.edu/kb/git-and-github/.md),
**FASSE does not allow the SSH protocol** for git. Use HTTPS with a
GitHub personal access token instead — for token creation, storage,
and per-command usage (including the plaintext-in-`.git/config`
gotcha), see
[`claude-code-github-pat-setup.md`](claude-code-github-pat-setup.md)
(the same PAT workflow Claude Code uses on Cannon; nothing FASSE-specific
changes about how the token itself is created or handled). For where to
put the cloned repo itself, see "Repository storage recommendations"
under "Cluster-specific extras" below.

Whichever cluster, rotate PATs periodically per your organization's
security policy, not just after a suspected compromise — see the
[Summary checklist](claude-code-github-pat-setup.md#summary-checklist).

**Proxy configuration for external repositories**:

If GitHub/GitLab/other external repos are unreachable from FASSE, configure the FASSE proxy (https://docs.rc.fas.harvard.edu/kb/proxy-settings/.md):

```bash
export http_proxy=http://rcproxy.rc.fas.harvard.edu:3128
export https_proxy=http://rcproxy.rc.fas.harvard.edu:3128
```

For persistent setup, add to `~/.bashrc`. **Critical**: Only use these proxy settings on FASSE nodes — setting this proxy on Cannon will break internet access.

**Troubleshooting proxy issues**:
- Verify you're on a FASSE node: `hostname` should show FASSE-specific naming
- Test connectivity: `curl -I https://github.com` should return HTTP headers
- For Git-specific issues: `git config --global http.proxy http://rcproxy.rc.fas.harvard.edu:3128`

Then identify yourself (either cluster):

```bash
git config --global user.name  "Your Name"
git config --global user.email "you@..."
```

## Patterns that work especially well on the cluster

### Testing pull requests in cluster environment

For reviewing and testing pull requests in the actual cluster environment:

```bash
# Method 1: Using git (available by default)
git fetch origin pull/142/head:pr-142
git checkout pr-142
salloc -p test -c 4 --mem=16G -t 2:00:00
# ... run the PR's tests where they'd actually run ...

# Method 2: Using gh CLI (if installed by user)
gh pr checkout 142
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

*Note: Requires installing GitHub CLI (`gh`)*

```bash
gh issue list --json number,title,labels,createdAt --limit 200 | jq ...
```

This approach beats clicking through the web UI for repository management. Claude is fluent at composing these queries.

## Default workflow: branch + PR, not direct commits to main

For any change to a repo with a remote, default to: create a
descriptive feature branch, commit there, push the branch, and open a
PR — don't commit directly to `main`/`master`. Treat this as the normal
shape of any change, not something you do only when asked.

This is a default, not an absolute — a user can explicitly say to skip
the PR step (e.g. a solo scratch repo with no remote or collaborators).
Don't invent that exception unprompted; if it isn't clear which applies,
ask.

This doesn't replace the confirm-before-push gate just below (pushing
to `main`/`master` still needs explicit authorization even if this
default is somehow bypassed) — it just means you shouldn't be pushing
to `main` in the first place. For the mechanics of the push+PR step
itself, see `## Pull request workflow` below.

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
- `gh pr close`, `gh issue close` — affect other people's work (*requires gh CLI*)
- `gh repo delete` — irreversible (*requires gh CLI*)

Asking for confirmation costs ~5 seconds; an unwanted force-push can
cost a teammate hours. Remember that even after confirmation, the
Claude Code sandbox gotcha above may mean the push has to happen
outside the session anyway.

## What's safe to do without confirmation

- `git status`, `git diff`, `git log`, `git show`
- `git add`, `git commit` (creating a new commit; never amending pushed)
- `git fetch`, `git pull --ff-only`
- `gh pr view`, `gh pr diff`, `gh pr checks`, `gh pr comments` (*requires gh CLI*)
- `gh issue view`, `gh issue list` (*requires gh CLI*)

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

## Hook failures and troubleshooting

If a pre-commit hook fails, the commit *did not happen*. So
`--amend`-ing afterward modifies the *previous* commit (potentially
losing other people's work). Instead:

1. See the hook's error
2. Fix the underlying issue
3. `git add` the fix
4. `git commit` (a new commit, not `--amend`)

**Common troubleshooting scenarios**:
- **Permission errors**: Ensure hook scripts are executable (`chmod +x .git/hooks/*`)
- **Missing dependencies**: Install required tools (linters, formatters) in your environment
- **Timeout on shared storage**: Consider moving repository to home directory for better hook performance
- **Authentication issues**: For hooks that access remote resources, verify credentials and network connectivity
- **Windows/WSL line ending issues**: Configure `git config core.autocrlf input` on WSL systems

## Pull request workflow

```bash
# After committing your changes on a branch
git push -u origin <branch>

# Method 1: Create PR via GitHub web UI (always available)
# Navigate to GitHub repository and click "Compare & pull request"

# Method 2: Using gh CLI (if installed)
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

When using the GitHub CLI, always pass the body via heredoc to preserve formatting. Use a tight
title (<70 chars), put detail in the body.

## HTTPS/PAT troubleshooting

Beyond the transient-403 gotcha in
[`claude-code-github-pat-setup.md`](claude-code-github-pat-setup.md#6-gotcha-a-transient-403-doesnt-necessarily-mean-bad-scopes),
also check: the token hasn't expired in GitHub settings, and `git
remote -v` doesn't show a stale/leaked token still embedded in the URL
(see that file's `.git/config` gotcha). On FASSE, a 403/timeout can
also just mean the proxy isn't configured — see proxy config above
before assuming it's a token problem.

For SSH-specific troubleshooting (human interactive use only — not
applicable to Claude Code sessions), see the "Alternatives" section of
[`claude-code-github-pat-setup.md`](claude-code-github-pat-setup.md).

## Cluster-specific extras

### Repository storage recommendations

- **Home directory (`~/`)**: Best for personal repositories and small projects — avoids lab quota pressure and provides fast metadata operations
- **Lab storage (`/n/holylabs/<lab_group>/`)**: Use for shared research repositories that need lab-wide access and long-term retention
- **Netscratch (`/n/netscratch/<lab_group>/`)**: Only for temporary development work — remember the 90-day purge policy

Avoid a lab's legacy/large paid-storage mount for an active clone if it
shows the rename issue below — see
[the `.git/config` rename gotcha](claude-code-github-pat-setup.md#5-gotcha-git-remote-set-url-can-fail-with-device-or-resource-busy).

### Performance considerations

- **Pre-commit hooks on shared storage** can be slow due to network and metadata operation overhead. For repositories with extensive hooks, consider:
  - Moving to home directory for better performance
  - Using local or faster storage tiers for active development
  - Caching hook dependencies locally
- **Large repository operations**: use a compute node (`salloc -p test -t 2:00:00`) rather than a login node; consider `git clone --depth 1` for large histories, then `git fetch --unshallow` later if full history turns out to be needed.

### Login node resource limits

Login nodes are shared resources with strict limits:
- **1 core, 8GB memory maximum per session**
- **5 sessions maximum per user**  
- **No intensive Git operations** — use `salloc` for large repository operations (cloning large repos, extensive history operations)

### Useful tools and resources

- **`gh repo clone <repo>`** (*requires installing gh CLI*): Provides same functionality as `git clone` plus sets up remote correctly for subsequent `gh` commands
- **FASRC User_Codes repository**: Community-contributed examples and workflows at https://github.com/fasrc/User_Codes
- **On FASSE**: `gh` commands (if installed) require GitHub reachability — if `gh auth login` or other `gh` commands fail, configure the FASSE proxy before troubleshooting authentication
