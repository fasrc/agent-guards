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
  (PAT) — see below and
  [`claude-code-github-pat-setup.md`](claude-code-github-pat-setup.md),
  which doesn't touch `~/.ssh` — or (b) have the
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

Generate an SSH key pair on the cluster (GitHub recommends ed25519):

```bash
ssh-keygen -t ed25519 -C "your_email@example.com"    # passphrase: see the tradeoff below
cat ~/.ssh/id_ed25519.pub                           # paste into GitHub → Settings → SSH keys
ssh -T git@github.com                                # verify connection
```

**Passphrase tradeoff**: FASRC's git page
(https://docs.rc.fas.harvard.edu/kb/git-and-github/) says this key
does not need `ssh-agent`. A passphrase with no agent means a prompt on
every push and fetch, and a non-interactive Claude Code Bash call
cannot answer that prompt. Choose one: a key with no passphrase that
lives only in your cluster `~/.ssh`, or a passphrase plus an
`ssh-agent` that the human starts outside Claude Code. Never share the
private key (the file without `.pub`). Login-node endpoints and
per-session limits are under "Login node resource limits" below; they
concern logging *into* Cannon, not git.

```bash
git clone git@github.com:<owner>/<repo>.git
# converting an existing HTTPS clone to SSH:
git remote set-url origin git@github.com:<owner>/<repo>.git
git remote -v                            # confirm
```

For the GitHub CLI (`gh`): FASRC's docs do not say whether `gh` is
installed, and earlier versions of this file assumed an Lmod module.
Check before assuming either way:

```bash
command -v gh || module spider gh      # a module hit → module load gh
```

If neither finds it, the user installs it. A package install is an
Approval Gate in CLAUDE.md — show what will be installed and confirm
first. Nothing in this file *requires* `gh`; every `gh` example has a
plain-`git` or web-UI alternative.

```bash
# Option 1: static binary from https://github.com/cli/cli/releases, unpacked into ~/bin
# Option 2: inside an *activated* vanilla mamba env (never base):
#   mamba install -y -c conda-forge gh
gh auth login
```

If a headless session can't open a browser: generate a Personal
Access Token at github.com → Settings → Developer settings → Tokens
(classic) with the `repo`, `read:org`, and `gist` scopes (`gh auth
login --help` lists these as the minimum; add `workflow` only if you
push workflow files), then `echo "ghp_xxxxx" | gh auth login --with-token`.

### SSH ControlMaster (laptop-side only — nothing to do on the cluster)

FASRC's ControlMaster page
(https://docs.rc.fas.harvard.edu/kb/using-ssh-controlmaster-for-single-sign-on/)
describes a `~/.ssh/config` on the user's **laptop**, so repeated
logins to the cluster reuse one authenticated connection. It does not
speed up git between the cluster and GitHub, and an on-cluster Claude
Code session cannot edit `~/.ssh` anyway (see the sandbox gotcha). If
the human wants it, they set it up on their laptop per that page.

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
   - **Keep a PAT-embedded clone in `$HOME` only.** The token sits in
     plaintext in `.git/config`, so anyone who can read the directory
     can read it. FASRC's rule is "a secure location, e.g. your home
     directory". Lab folders (`/n/holylabs/<lab_group>/`) and netscratch
     (`/n/netscratch/<lab_group>/`) are group-readable by design — never
     put a clone with a token in its remote URL there.
   - **Better: don't leave the token in the URL at all.** Clone with it,
     then reset the remote to the plain URL and pass the token inline
     per command. That is the workflow in
     [`claude-code-github-pat-setup.md`](claude-code-github-pat-setup.md),
     and it is safe on any tier.
   - **Credential handling**: Treat like any sensitive credential per
     CLAUDE.md Security Rules — `git remote -v` prints the token, so
     keep that output out of logs, job scripts, and transcripts.
   - **Audit regularly**: Review and rotate PATs according to your
     organization's security policy

**Proxy configuration for external repositories**:

If GitHub/GitLab/other external repos are unreachable from FASSE, configure the FASSE proxy (https://docs.rc.fas.harvard.edu/kb/proxy-settings/):

```bash
export http_proxy=http://rcproxy.rc.fas.harvard.edu:3128
export https_proxy=http://rcproxy.rc.fas.harvard.edu:3128
```

For persistent setup, add to `~/.bashrc`. **Critical**: Only use these proxy settings on FASSE nodes — setting this proxy on Cannon will break internet access.

**Troubleshooting proxy issues**:
- Confirm you're on FASSE before setting the proxy. `hostname` is only
  conclusive on login nodes (`fasselogin*`): FASRC's own proxy page
  shows a FASSE compute node named `holy7c26512`, which looks like a
  Cannon node. Two better tells: `salloc` is disabled on FASSE, and
  `curl -I https://github.com` fails there until the proxy is set.
- Test connectivity after setting it: `curl -I https://github.com` should return HTTP headers
- For Git-specific issues: `git config --global http.proxy http://rcproxy.rc.fas.harvard.edu:3128` (safe as a global setting on FASSE — its home directory is separate from Cannon's)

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
salloc -p test -c 4 --mem=16G -t 2:00:00   # Cannon only: FASSE has no salloc, use a FASSE OOD shell
# ... run the PR's tests where they'd actually run ...

# Method 2: Using gh CLI (if available — see setup above)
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

## What requires explicit user authorization

These actions are destructive or visible to others; pause and confirm
before doing any of them:

- `git push` to `main`/`master` (and *never* force-push to those)
- `git push --force` / `git push --force-with-lease` (force-with-lease
  is safer but still rewrites the remote)
- `git rebase -i` / `git commit --amend` after the commit has been
  pushed
- `git reset --hard`, `git checkout -- .`, `git restore .`,
  `git clean -fd` (`git restore --staged .` only unstages; the working
  tree is untouched, so it is safe)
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
- `gh pr view`, `gh pr view --comments`, `gh pr diff`, `gh pr checks` (*requires gh CLI*; `gh pr comments` does not exist, and `gh pr comment` — singular — **posts** a comment)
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
- **Permission errors**: a hook script without the executable bit is skipped or fails. `chmod` is an Approval Gate in CLAUDE.md — name the exact file (`chmod +x .git/hooks/pre-commit`, not `.git/hooks/*`) and confirm first
- **Missing dependencies**: hooks need their linters and formatters on `PATH` — install them inside the activated env (a package install is an Approval Gate)
- **Slow hooks on Lustre**: see "Performance considerations" below
- **Authentication issues**: hooks that reach GitHub obey the same SSH/HTTPS rules as above (plus the proxy on FASSE)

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

**SSH authentication failures** (Cannon only). The human runs these
outside Claude Code: the agent cannot reach `~/.ssh`, and `chmod` is
an Approval Gate.
- Test the GitHub connection: `ssh -T git@github.com`
- The private key must be owner-only: `ls -l ~/.ssh/id_ed25519` should show `-rw-------`; if not, `chmod 600 ~/.ssh/id_ed25519`
- If the key has a passphrase, load it into an agent: `ssh-add ~/.ssh/id_ed25519`, then `ssh-add -l` to confirm
- GitHub 2FA does not apply to SSH keys; it affects only the web UI and HTTPS, where a PAT replaces the password. FASRC's OpenAuth 2FA is a different system and affects only logging *into* the cluster

**HTTPS/PAT issues**:
- Verify token hasn't expired in GitHub settings
- Ensure token has correct scopes/permissions for the operation
- Check whether the remote URL embeds the token: `git remote -v` (treat that output as a secret)
- For proxy issues on FASSE: verify `http_proxy`/`https_proxy` are set (see above)

### Performance and storage issues

**Large repository operations**:
- Clone large repos from a compute node, not a login node: `salloc -p test -c 2 --mem=8G -t 2:00:00` (Cannon; FASSE has no `salloc` — use a FASSE OOD shell)
- Consider shallow clones for large histories: `git clone --depth 1`
- Use `git fetch --unshallow` later if full history is needed

## Cluster-specific extras

### Repository storage recommendations

- **Home directory (`~/`)**: default for code. Small repos fit in the home tier, avoid lab quota pressure, and home is the only tier private enough for a PAT-embedded remote (see the FASSE section)
- **Lab storage (`/n/holylabs/<lab_group>/`)**: shared repos the whole lab edits. Group-readable — never with a token in the remote URL
- **Netscratch (`/n/netscratch/<lab_group>/`)**: throwaway checkouts only — the 90-day purge deletes idle clones

### Performance considerations

- **Pre-commit hooks on Lustre** (`/n/holylfs*`) can be slow: hooks do many small file reads, and Lustre metadata operations are the bottleneck. If a repo is unbearable there, move the working copy to `~/` or `/n/holylabs/...` and compare

### Login node resource limits

Per FASRC (https://docs.rc.fas.harvard.edu/kb/terminal-access/):
`login.rc.fas.harvard.edu` lands on a login node in Boston or Holyoke;
`boslogin.rc.fas.harvard.edu` / `holylogin.rc.fas.harvard.edu` target
one datacenter. Login nodes are shared, with hard limits:
- **1 core and 8GB memory per session**
- **5 sessions maximum per user**
- **No heavy git operations** — clone large repos or rewrite long histories from a compute node (`salloc` on Cannon; OOD on FASSE)

### Useful tools and resources

- **`gh repo clone <repo>`** (*requires gh CLI*): same as `git clone` plus sets up the remote correctly for subsequent `gh` commands
- **FASRC User_Codes repository**: FASRC-maintained examples and workflows at https://github.com/fasrc/User_Codes — also the example repo in FASRC's git docs
- **On FASSE**: `gh` commands (if installed) require GitHub reachability — if `gh auth login` or other `gh` commands fail, configure the FASSE proxy before troubleshooting authentication
- **Agent-facing PAT walkthrough**: [`claude-code-github-pat-setup.md`](claude-code-github-pat-setup.md) — clone and push from a Claude Code session with a fine-grained PAT, no `gh` required
