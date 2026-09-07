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

Generate an SSH key pair (ed25519 is recommended for security and performance):

```bash
ssh-keygen -t ed25519 -C "your_email@example.com"    # ALWAYS use a strong passphrase for security
cat ~/.ssh/id_ed25519.pub                           # paste into GitHub → Settings → SSH keys
ssh -T git@github.com                                # verify connection
```

**Security best practices**:
- **Passphrase protection**: Always use a strong passphrase for SSH keys — this is critical for cluster security
- **Key management**: Store SSH keys securely and never share private keys
- **Regular rotation**: Consider rotating SSH keys periodically per your security policy

**Connection endpoints**: Use `login.rc.fas.harvard.edu` as the primary endpoint, or datacenter-specific options `boslogin.rc.fas.harvard.edu` / `holylogin.rc.fas.harvard.edu` if needed. Login sessions are limited to 1 core, 8GB memory, with 5 sessions max per user.

**Troubleshooting authentication**:
- **Two-factor authentication timing**: If 2FA verification fails, ensure system clock is accurate and retry
- **Windows/WSL users**: Use Windows Subsystem for Linux or Git Bash; ensure proper SSH agent setup
- **Connection timeouts**: May indicate network issues or incorrect endpoints — verify hostname and try alternate datacenter endpoints

```bash
git clone git@github.com:<owner>/<repo>.git
# converting an existing HTTPS clone to SSH:
git remote set-url origin git@github.com:<owner>/<repo>.git
git remote -v                            # confirm
```

For the GitHub CLI (`gh`) - **note that `gh` is not available on FASRC clusters by default and must be installed by users**:

```bash
# Install gh CLI first (example methods):
# - Download from https://github.com/cli/cli/releases
# - Use conda/mamba: mamba install gh --channel conda-forge
# - Or other installation method per your preference

gh auth login
```

If a headless session can't open a browser, don't pipe a raw token
into `gh auth login --with-token` (`echo "ghp_xxxxx" | ...` typically
lands the token in shell history). For a Claude Code session
specifically, skip `gh auth login` entirely — use the direct PAT+git
workflow in
[`claude-code-github-pat-setup.md`](claude-code-github-pat-setup.md),
the canonical setup for this account.

### SSH ControlMaster for performance optimization

For frequent Git operations, SSH ControlMaster provides significant performance benefits through connection multiplexing and single sign-on. This is especially valuable on Cannon where network latency can impact Git workflows.

**Benefits**:
- Faster subsequent Git operations (no repeated authentication)
- Single authentication for multiple SSH connections
- Reduced network overhead for Git push/pull operations

**Setup**: Add to your `~/.ssh/config`:

```bash
Host cannon login.rc.fas.harvard.edu boslogin.rc.fas.harvard.edu holylogin.rc.fas.harvard.edu
    ControlMaster auto
    ControlPath ~/.ssh/control-%r@%h:%p
    ControlPersist 600
    ServerAliveInterval 30
    ServerAliveCountMax 3
```

**Background connection**: For long Git sessions, establish a background master connection:

```bash
ssh -CX -o ServerAliveInterval=30 -fN login.rc.fas.harvard.edu
```

**Important considerations**:
- All connections depend on the master connection staying alive
- X11 forwarding (`-X`) may not work properly with ControlMaster
- Close background connections when done: `ssh -O exit login.rc.fas.harvard.edu`

### FASSE: SSH is unavailable — use HTTPS with a PAT

Per FASRC's docs (https://docs.rc.fas.harvard.edu/kb/git-and-github/),
**FASSE does not allow the SSH protocol** for git. Use HTTPS with a
GitHub personal access token instead:

1. **Create a Personal Access Token**:
   - **Fine-grained PATs** (recommended): Grant specific repository access with "Contents" (read/write) and "Metadata" (read) permissions
   - **Classic tokens**: Use `repo` scope for private repositories, `public_repo` for public repositories only
   - Both token types work; fine-grained offers better security through limited scope

2. **Clone or configure remote with embedded token**:
   ```bash
   git clone https://<username>:<PAT>@github.com/<owner>/<repo>.git
   # or, for an existing clone:
   git remote set-url origin https://<username>:<PAT>@github.com/<owner>/<repo>.git
   ```

3. **Critical security considerations**:
   - **Private storage required**: Keep repositories in `$HOME`, your lab folder (`/n/holylabs/<lab_group>/`), or netscratch location (`/n/netscratch/<lab_group>/`) as appropriate for your research workflow
   - **Plaintext exposure**: PAT is stored in plaintext in `.git/config` and visible to anyone with directory access
   - **Credential handling**: Treat like any sensitive credential per CLAUDE.md Security Rules
   - **Audit regularly**: Review and rotate PATs according to your organization's security policy

**Proxy configuration for external repositories**:

If GitHub/GitLab/other external repos are unreachable from FASSE, configure the FASSE proxy (https://docs.rc.fas.harvard.edu/kb/proxy-settings/):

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

## Additional troubleshooting

### Authentication and connectivity issues

**SSH authentication failures**:
- Verify SSH agent is running: `ssh-add -l`
- Test SSH connection: `ssh -T git@github.com`
- Check SSH key permissions: `chmod 600 ~/.ssh/id_ed25519`
- For passphrase issues: `ssh-add ~/.ssh/id_ed25519`

**HTTPS/PAT issues**:
- Verify token hasn't expired in GitHub settings
- Ensure token has correct scopes for the operation
- Check if repository URL includes the token: `git remote -v`
- For proxy issues on FASSE: verify proxy environment variables are set correctly

**Two-factor authentication (2FA)**:
- Ensure system time is synchronized (important for TOTP codes)
- Use app-generated codes rather than SMS when possible
- For SSH keys: 2FA doesn't affect SSH key authentication (only web and HTTPS)

### Performance and storage issues

**Large repository operations**:
- Use compute nodes for large clones: `salloc -p test -t 2:00:00`
- Consider shallow clones for large histories: `git clone --depth 1`
- Use `git fetch --unshallow` later if full history is needed

**Cross-platform development**:
- **Windows/WSL**: Configure line endings properly (`git config core.autocrlf input`)
- **File permissions**: Be aware of executable bit differences between Windows and Unix
- **Path length limits**: Windows has shorter path limits than Unix systems

## Cluster-specific extras

### Repository storage recommendations

- **Home directory (`~/`)**: Best for personal repositories and small projects — avoids lab quota pressure and provides fast metadata operations
- **Lab storage (`/n/holylabs/<lab_group>/`)**: Use for shared research repositories that need lab-wide access and long-term retention
- **Netscratch (`/n/netscratch/<lab_group>/`)**: Only for temporary development work — remember the 90-day purge policy

### Performance considerations

- **Pre-commit hooks on shared storage** can be slow due to network and metadata operation overhead. For repositories with extensive hooks, consider:
  - Moving to home directory for better performance
  - Using local or faster storage tiers for active development
  - Caching hook dependencies locally

### Login node resource limits

Login nodes are shared resources with strict limits:
- **1 core, 8GB memory maximum per session**
- **5 sessions maximum per user**  
- **No intensive Git operations** — use `salloc` for large repository operations (cloning large repos, extensive history operations)

### Useful tools and resources

- **`gh repo clone <repo>`** (*requires installing gh CLI*): Provides same functionality as `git clone` plus sets up remote correctly for subsequent `gh` commands
- **FASRC User_Codes repository**: Community-contributed examples and workflows at https://github.com/fasrc/User_Codes
- **On FASSE**: `gh` commands (if installed) require GitHub reachability — if `gh auth login` or other `gh` commands fail, configure the FASSE proxy before troubleshooting authentication
