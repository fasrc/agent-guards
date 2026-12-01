# `global/` — account-wide templates

Deploys to `~/.claude/` on any Cannon/FASSE account. Unlike
`etc/claude-code/` (admin-deployed, cannot be overridden) or `per-project/`
(deployed into a single repo), everything here lands in a user's own home
directory — fixed/universal content plus the one-time, per-account facts
that content depends on.

## Files at a glance

```mermaid
flowchart LR
    CM["CLAUDE.md"] -->|"@-imports"| AM["account.md"]
    ST["settings.json"] -->|"merges with"| SL["settings.local.json"]
    SK1["skills/cannoncluster/"]
    SK2["skills/account-setup/"] -->|"resolves"| AM
    SK2 -->|"resolves <your_lab> in"| SL
    HK["hooks/*.sh"] -->|"wired via hooks key in"| ST
```

| File | Deploys to | Edited per account? | Purpose |
|---|---|---|---|
| `CLAUDE.md` | `~/.claude/CLAUDE.md` | No — fixed, identical | Account standard: job mechanics, git workflow, env/shell hygiene, workspace hygiene |
| `account.md` | `~/.claude/account.md` | Yes — resolved once | Identity, FASSE status, default partition, storage-tier paths, env-manager preference |
| `settings.json` | `~/.claude/settings.json` | No — fixed, no placeholders | Baseline config + universal permission allow/ask/deny lists |
| `settings.local.json` | `~/.claude/settings.local.json` | Yes — `<your_lab>` substitution only | Per-account permission counterpart (netscratch read/edit) |
| `hooks/*.sh` | `~/.claude/hooks/` (wired via `settings.json`'s `hooks` key) | No | Runtime checks a static glob can't express |
| `skills/cannoncluster/` | `~/.claude/skills/cannoncluster/` | No | Cannon/FASSE mechanics reference, loaded on demand |
| `skills/account-setup/` | `~/.claude/skills/account-setup/` | No | Drives the discovery pass that resolves `account.md` / `settings.local.json` |

## `CLAUDE.md` — account standard

Fixed for every unprivileged account; imports `account.md` via
`@~/.claude/account.md`. **Contains no FASRC cluster policy** — that's
managed-tier content, and both files load every session, so restating it
here would be pure context cost and a second place to drift. If
`account.md`'s `Managed tier present` field reads `no`, this file tells
Claude to say the policy tier is absent rather than proceed as if loaded.

Defines: the login-vs-compute-vs-private-node hostname test; "read the
`cannoncluster` skill before cluster work" plus the mechanics that must
hold even if the skill never loads (`sbatch` for anything unattended, a job
ID isn't proof of progress, never guess partition limits); git defaults to
branch → commit → push → PR; environment/shell hygiene (don't install from
memory, keep `conda init` out of login files); this account's own gates
(package installs, push-to-main, no git-credential-helper); workspace
hygiene (clean up scratch files, know where output lands).

## `account.md` — per-account identity & defaults

Template for `~/.claude/account.md`. Holds exactly what varies per account
and must be resolved once, not re-derived every session:

| Field | Holds | Resolved by |
|---|---|---|
| Identity | username, uid, primary lab group, secondary groups | `whoami` / `id -Gn $USER` |
| FASSE access | yes/no | `id -Gn $USER`, read by `CLAUDE.md`'s FASSE check instead of re-querying each session |
| Defaults | SLURM partition (+ debug/GPU variants), storage-tier paths, env-manager preference | `spart`, `quota`, lab/PI confirmation for privileged-partition and paid-tier judgment calls |

The `<your_lab>` substitution in `settings.local.json` is part of the same
discovery pass — a pure text substitution of the resolved primary lab
group, never a chance to add/remove permission entries.

## `skills/account-setup/` — the discovery pass

Drives the *how*: discovery commands (`whoami`, `groups`, `spart`,
`quota`, …), writing results into the matching `account.md` bullet, the
`<your_lab>` substitution mechanic, and when to re-run a single bullet vs.
the whole file (new lab, new group, new default partition). Invoked
whenever `account.md` is missing or still has an unresolved placeholder —
not first-run only.

## `settings.json` — baseline config + universal permission lists

Security-conservative defaults: disables telemetry/error reporting, scrubs
subprocess env vars, disables `disableBypassPermissionsMode`, denies the
`filesystem`/`shell`/`puppeteer` MCP servers (mirrored into
`managed-settings.json` since `deniedMcpServers` merges from every source).
`allowManagedMcpServersOnly` was considered and rejected — it locks to an
undefined `managedMcpServers` key and would disable those three denies.

### Allow (no prompt)

| Rule | Why |
|---|---|
| Read/Edit `/n/holylabs/**` | Unix group perms already gate what's writable; this only avoids a redundant prompt |
| `module --version` / `module avail *` / `module load *` | Read-only or additive, no destructive path |
| `WebFetch(docs.rc.fas.harvard.edu)` | The one sanctioned policy-lookup domain |
| Local/idempotent git (`diff`, `status`, `log`, `show`, `add`, `commit`, `fetch`, `pull --ff-only`, `branch`, `checkout -b`) | This repo's own `references/git-on-cannon.md` already calls these safe without confirmation |
| `sacct *`, `jobstats *`, `seff *`, `seff-account *` | Accounting-DB reads, not live-controller queries — same exemption this repo's prose states for `sacct` by name |
| `uniq *` | Inert text filter, same class as `wc`/`grep`/`head`/`tail` |
| Inert `conda` subcommands (`activate`/`deactivate`/`list`/`env list`/`info`/`env export`) | No destructive effect |
| `grep * ~/.gh-pat-store/*` | One narrow, named carve-out for the documented PAT workflow — scoped to this path because `deny` can't be carved out of mid-pattern |
| `git push *` | Pushing a feature branch is the normal last step of this repo's own default workflow; narrower `*main*`/`*master*`/`--force` `ask` rules still win regardless, and the push-main hook independently re-checks the real destination |

`squeue`/`scontrol`/`sinfo`/`showq`/`lsload` are **deliberately not**
allow-listed, even though read-only and unprivileged-executable — the
prompt is the rate-limit checkpoint on the shared Slurm controller, not
removable friction.

### Ask (prompts every time, entirely user tier)

| Rule | Why not managed |
|---|---|
| `rm -rf *`, `chmod *`/`chown *` | — |
| any `curl *`/`wget *` | Covers every call, not just piped ones — Claude Code splits on `\|` before matching, so no pattern isolates the piped form alone |
| `ssh *`/`scp *`/`rsync *`/`rclone *`/`globus *` | — |
| user-level installs (`npm`/`pip`/`conda`/`mamba`/`uv`/`cargo`/`gem`/`brew`) | — |
| `git push` to `main`/`master`, any force-push | — |
| `nc`/`ncat`/`netcat`/`telnet`/`ftp`/`sshpass` | — |
| `apptainer`/`singularity exec`/`run` | Can bind-mount host paths and run arbitrary code outside what a command-text rule can see; legitimate FASRC tool, so gated not denied |

**Why none of this is managed**: an `ask` rule is not auto-approved by any
permission mode, and a non-interactive run denies anything that would
prompt — a managed gate would be a capability no scripted agent could ever
use. At the user tier, the affected person can lift one for their own
automated run.

### Deny (absolute, mirrors `managed-settings.json`'s deny list plus user-only additions)

| Category | Examples |
|---|---|
| Env/secret files | `.env*`, `.envrc`, `secrets/**`, `.secrets/**` |
| Keys | GPG, private SSH (`id_rsa`/`id_ed25519`/`id_ecdsa`/`id_dsa`, `*.pem`, `*.key`) |
| Cloud credentials | `.aws`, `.kube`, `.config/gcloud`, `.azure`, `.docker/config.json` |
| Git/network credentials | `.git-credentials`, `.netrc` |
| Ecosystem tokens | `.pypirc`, `.npmrc`, `.Renviron` |
| Research-transfer credentials | `.irods`, `.globus*`, `.ncbi`, `*.ngc` |
| DB credentials | `.pgpass`, `.my.cnf` |
| Generic | shell history, anything `*credentials*`/`*secret*`/`*_token` |
| Commands | `env`/`printenv`/`set`, `nmap`, `sudo`, root-only package managers (`dnf`/`yum`/`rpm`, `systemctl`) |

**`~/.ssh` is not denied wholesale, deliberately** — SSH to one's own
compute job is a sanctioned monitoring workflow
([kb/ssh-to-a-compute-node](https://docs.rc.fas.harvard.edu/kb/ssh-to-a-compute-node/.md))
requiring a visible keypair/`authorized_keys` entry. `authorized_keys`,
`config`, `known_hosts`, `*.pub` are readable; private keys are denied by
name. Residual gap: a private key with a non-standard name and no
`.pem`/`.key` extension is readable.

`~/.gh-pat-store/**` is denied for `Read`/`cat`/`head`/`tail`/`less`/`more`
— the allowed `grep` above is the only sanctioned way to touch it, by
design: it confirms a variable name or extracts one value inline, never
prints the full token.

**Denying a read does not stop a secret being used.** `Read`/`Edit` rules
bind Claude's file tools, not the shell. An automated run authenticates via
`GIT_ASKPASS`/a credential-helper script or an exported variable the shell
expands without Claude seeing it. What's forbidden is reaching for `cat`
because `Read` was denied — that's routing around a denial.

### Landmines

| Issue | Detail |
|---|---|
| Path anchoring | `//path` = absolute from filesystem root, `~/path` = home-relative, `/path` = relative to *the settings file's own location*, bare `path` = relative to *current directory*. Since these ship in **user** settings (not project-local), only `//` and `~/` apply across every project — a bare `Read(.env)` would protect only the directory Claude happens to start in. Every deny entry here is `//**/`-anchored; keep it that way |
| Rule precedence | `deny` → `ask` → `allow`, first match wins |
| Bash rules match text, not programs | `Bash(curl *)` doesn't stop `/usr/bin/curl` or `sh -c 'curl …'` — sandboxing is the real enforcement, not the glob |
| Deploying this file | **Merge, never overwrite.** This is a deliberately *partial* template (env vars, permission lists, denied MCP servers, `hooks` only) — a live `~/.claude/settings.json` commonly has other top-level keys Claude Code itself writes (`enabledPlugins`, `effortLevel`, …) that a plain `cp` would silently delete. Always diff first; same caution applies to `per-project/settings.json` deployments |

## `hooks/` — runtime checks a static glob can't do

Both deliberately `ask` (never `deny` — a hook can't tell intent from
context, and "solo scratch repo, no remote" is a legitimate exception):

| Script | Fires on | Catches |
|---|---|---|
| `git-commit-on-main.sh` | any `git commit` | `HEAD` is `main`/`master` **and** the repo has a remote — the "no remote" exception can't be expressed as a static permission glob |
| `git-push-main-check.sh` | any `git push` | Resolves the actual push destination via git's own upstream-tracking state (or treats `--all`/`--mirror` as always-ask) — catches a bare `git push` or `git push origin HEAD` landing on main even when the literal text "main" never appears |
| `slurm-sbatch-burst-check.sh` | `sbatch` submissions | Session-scoped burst-rate circuit breaker — enforces the 0.5–1s pacing / submission-rate guidance a permission glob can't count |

Wired in as the `hooks` entry of `settings.json` — merge with, don't
replace, any existing `hooks` entry in a deployed `~/.claude/settings.json`.

## `settings.local.json` — per-account permission counterpart

Mirrors `account.md`'s role for permissions: only the entries that
genuinely vary per account. Currently two allow entries —
`Read(//n/netscratch/<your_lab>/**)` and `Edit(//n/netscratch/<your_lab>/**)`
— mirroring the same read/edit pairing `settings.json` applies to
`/n/holylabs/**`. `<your_lab>` is resolved by the `account-setup` skill's
discovery pass: a pure text substitution, never a chance to add/remove
other permission entries.

## `skills/cannoncluster/` — the maintained cluster-mechanics reference

| File | Purpose |
|---|---|
| `SKILL.md` | Login-vs-compute distinction, FASSE detection, concrete `salloc` recipes, filesystem tier table, disconnect resilience via `sbatch`, top-10 gotcha list |
| `references/claude-code-github-pat-setup.md` | Fine-grained PAT workflow: store at `~/.gh-pat-store/local.env` (`chmod 700`/`600`), never read via bare `env`, extract inline then `unset` |
| `references/filesystems.md` | Exact quota/tier table (home, `/n/holylabs`, paid tiers, `/n/netscratch`, `/scratch`, `$TMPDIR`); large-filesystem gotchas |
| `references/git-on-cannon.md` | SSH setup for Cannon vs. mandatory HTTPS+PAT for FASSE; authorization-required ops list vs. safe-without-confirmation ops |
| `references/gotchas.md` | Extended catalogue: job submission, allocations, filesystems, Python/Lmod, git/GitHub, permissions/groups |
| `references/partitions.md` | Full partition table with exact specs and GPU flag syntax |
| `references/performance.md` | Resource sizing via `jobstats`/`seff`, thread-count env vars, `scrontab` review protocol |
| `scripts/check_quota.sh` | Wraps `quota` across `$HOME` + lab's `/n/holylabs` and `/n/netscratch` paths |
| `scripts/tally_claude_users.sh` | Scans `/n/home??/*/` for `.claude/` adoption, distinguishing has/absent/unreadable (mode-700) homedirs |
| `templates/cpujob.sbatch`, `templates/gpujob.sbatch` | Ready-to-copy `sbatch` skeletons — labeled as illustrative minimums, not limits |

**Gotchas worth knowing before reading the full reference:**
- SSH-based git push/pull usually can't work from inside a Claude Code
  sandbox session — use HTTPS+PAT, or have the human push.
- `serial_requeue` is the default partition if `-p` is omitted, and it's
  preemptible — don't assume an omitted `-p` means something safer.
- A submitted job isn't a running job: check `Reason`/`StartTime`, since a
  maintenance reservation can silently defer a job that fits under the time
  ceiling.
