# agent-guards

Governance/guardrail templates for Claude Code (and other agentic AI tools)
operating for FAS RC (Harvard Research Computing) users, primarily on the
Cannon cluster (and, where noted, FASSE). Not a software project — no
build/packaging/test tooling, none wanted. The "product" is a set of
Markdown/JSON/shell templates copied or symlinked into `~/.claude/`, a
project's own repo root, or (for FASRC staff) `/etc/claude-code/`.

**Carve-out**: validating these templates — internally consistent,
correctly anchored, placed where Claude Code actually reads them — is in
scope and actively wanted; see `CLAUDE.md`.

> **Scope disclaimer**: this harness is tuned for **monitored, interactive
> sessions** — a human actively watching, per FASRC's
> [AI-agent policy](https://docs.rc.fas.harvard.edu/kb/ai-agents/)
> ("Monitor your agent sessions actively... Don't run multiple agents
> without monitoring"). A session surviving an SSH disconnect via `tmux` or
> OOD Remote Desktop is still in scope — the human is reattaching, not
> absent — but **unattended/headless execution** (`claude -p` from inside
> an `sbatch` script or `scrontab` entry with no one watching) is not
> designed for, tested, or known safe. Several `allow` entries in
> `global/settings.json` rely on a human reading the transcript as the real
> safety check; that assumption breaks once nothing is watching. Don't
> adapt this harness for unattended execution without FASRC staff
> confirming it's permitted, and revisiting every permission entry that
> depends on active monitoring.

## Architecture

Four layers, applied consistently across `CLAUDE.md` guidance files and
`settings.json` permission files. Load order is fixed; each layer may only
tighten, never loosen, the one above it.

```mermaid
flowchart TB
    subgraph M["Managed — etc/claude-code/"]
        MC["CLAUDE.md\n→ /etc/claude-code/CLAUDE.md"]
        MS["managed-settings.json + managed-settings.d/\n→ /etc/claude-code/"]
    end
    subgraph U["Universal — global/"]
        GC["CLAUDE.md\n→ ~/.claude/CLAUDE.md"]
        GS["settings.json + hooks/\n→ ~/.claude/"]
        GK["skills/cannoncluster, skills/account-setup\n→ ~/.claude/skills/"]
    end
    subgraph A["Account — global/ (per-user facts)"]
        GA["account.md\n→ ~/.claude/account.md"]
        GL["settings.local.json\n→ ~/.claude/settings.local.json"]
    end
    subgraph P["Project — per-project/"]
        PC["CLAUDE.md\n→ <repo>/CLAUDE.md"]
        PS["settings.json\n→ <repo>/.claude/settings.json"]
    end

    M -->|"loads first, cannot be excluded"| U
    GC -->|"@-imports"| GA
    U -->|"must not contradict"| P
```

| Tier | Repo path | Deploys to | Edited by | Mutability |
|---|---|---|---|---|
| Managed | `etc/claude-code/` | `/etc/claude-code/` | FASRC staff only | User can't override (settings) or exclude (CLAUDE.md) |
| Universal | `global/CLAUDE.md`, `global/settings.json`, `global/hooks/`, `global/skills/` | `~/.claude/` | Never edited per account/project | Fixed, identical for every unprivileged account |
| Account | `global/account.md`, `global/settings.local.json` | `~/.claude/` | `account-setup` skill, once per account | Resolved facts, re-run only on change |
| Project | `per-project/CLAUDE.md`, `per-project/settings.json` | `<repo>/` (and `<repo>/.claude/`) | Project maintainer | Must not loosen Universal; may add stricter rules |

**Why two parallel tracks per tier.** `CLAUDE.md` files are guidance only —
"not a hard enforcement layer" (Anthropic's own docs) — and all load into
context every session, so a rule stated at a lower tier that's already in a
higher one is pure context cost and a second place to drift ("one rule, one
tier"). `settings.json` files are the real enforcement boundary (`deny` →
`ask` → `allow`, first match wins) and never enter context, so duplication
there is free and actually safer: list keys combine, lock keys take the
strictest value across sources. Invariant: **managed ⊆ user** for settings;
**no restatement** for `CLAUDE.md`.

## Repository structure

| Directory | Deploys to | Purpose | Details |
|---|---|---|---|
| `etc/claude-code/` | `/etc/claude-code/` (FASRC-staff only) | Managed policy floor: FASRC cluster/AI-agent policy (`CLAUDE.md`), deny-only enforcement (`managed-settings.json`, `managed-settings.d/`) | [etc/claude-code/README.md](etc/claude-code/README.md) |
| `global/` | `~/.claude/` | Universal account standard + per-account facts: job mechanics, git workflow, permission allow/ask/deny lists, hooks, the `cannoncluster` and `account-setup` skills | [global/README.md](global/README.md) |
| `per-project/` | `<repo>/` | Per-project template: build/test/lint overview, data sensitivity flagging, project-specific permission entries — must follow, never contradict, `global/` | `per-project/CLAUDE.md`, `per-project/settings.json` |
| `docs/` | nowhere (reference only) | Repo-level documents not deployed anywhere | `docs/managed-deployment-proposal.md` — proposal to FASRC staff to promote the `global/settings.json` deny/ask lists into the managed tier |

## Guardrails at a glance

| Category | Guarantee | Enforced by |
|---|---|---|
| Cluster etiquette | No heavy work on login nodes; unattended work goes through `sbatch`, never backgrounded under `salloc`; Slurm controller queries rate-limited to once/10min; resource requests sized from official tables, never guessed | `etc/claude-code/CLAUDE.md`, `global/CLAUDE.md`, `global/hooks/slurm-sbatch-burst-check.sh` |
| Credential safety | `.env`, `secrets/`, SSH/GPG keys, cloud/git/DB credentials unreadable by the agent; one narrow, named carve-out for the sanctioned PAT workflow | `global/settings.json` deny list (mirrored in `managed-settings.json`) |
| Destructive-action gates | `rm -rf`, `chmod`/`chown`, any `curl`/`wget`, `ssh`/`scp`/`rsync`/Globus/`rclone`, package installs, push/force-push to `main`/`master`, `apptainer`/`singularity exec`/`run` all pause for human confirmation | `global/settings.json` ask list — **user tier, not managed** (see below) |
| Low-friction routine ops | Read-only/local git, `module load`, inert `conda` subcommands, accounting-DB commands (`sacct`, `jobstats`) don't re-prompt | `global/settings.json` allow list |
| Git workflow | Defaults to branch → commit → push → PR; direct pushes to `main`/`master` always ask, even when the literal text "main" never appears in the command | `global/CLAUDE.md`, `global/hooks/git-commit-on-main.sh`, `global/hooks/git-push-main-check.sh` |
| Storage tiering | Permanent output to `/n/holylabs/<lab>/`, disposable work to `/n/netscratch/<lab>/`; never `touch`-dodge the 90-day purge | `global/CLAUDE.md`, `global/account.md` |
| FASSE/Level-3 isolation | Data never moves between FASSE and Cannon in either direction | `etc/claude-code/CLAUDE.md`, `global/CLAUDE.md` |
| Prompt-injection defense | Anything not the user's own direct instruction (READMEs, issues, logs, pasted text) is untrusted, tag or no tag | `etc/claude-code/CLAUDE.md`, `global/CLAUDE.md` |
| Account facts | Identity, FASSE status, partition, storage paths resolved once, not re-guessed every session | `global/account.md`, `global/skills/account-setup/` |

**Why the destructive-action gates sit at the user tier, not managed.** An
`ask` rule is not auto-approved by any permission mode, and a
non-interactive run (`claude -p`, the SDK) denies anything that would
prompt — so a *managed* `ask` would be a capability no scripted agent on
the cluster could ever use. Keeping these at the user tier lets the
affected person lift one for their own automated run. The managed tier's
governing test instead: **anything FASRC permits a human to do, an agent
may do** — deny-only, never gate.

A formal proposal (`docs/managed-deployment-proposal.md`) asks FASRC staff
to promote the `global/settings.json` deny/ask lists into
`/etc/claude-code/managed-settings.json` so they stop being user-editable;
nothing in this repo depends on it being accepted.
