# FAS RC Cannon/FASSE — account standard for unprivileged accounts

> Fixed, identical for every unprivileged FAS RC account — no placeholders.
> Account facts live in the imported `~/.claude/account.md`; project
> exceptions live in that project's own `CLAUDE.md`. **FASRC cluster policy
> is not in this file** — the managed tier (`/etc/claude-code/CLAUDE.md`)
> loads first and can't be excluded: login-node limits, Slurm cadence, job
> pacing, FASSE separation, scratch purge, AUP/DUA, permission semantics,
> untrusted-content handling are all managed-tier content. This file carries
> only what managed can't know or shouldn't impose: account facts, job
> mechanics, personal workflow preferences.

Resolved identity, FASSE status, and defaults import automatically via
@~/.claude/account.md (template: `global/account.md`). If missing, has an
unresolved "run `...`" placeholder, or a fact may be stale, **invoke the
`account-setup` skill first** — it also resolves the lab-group placeholder in
`~/.claude/settings.local.json`. Never resolve account facts into this file.
If `account.md`'s **Managed tier present** reads `no`, FASRC policy is **not**
loaded this session — say so before doing cluster work.

## Where am I?
Cannon login nodes: `bosloginXX`/`holyloginXX`. Compute: `holy8aNNNNN` (varies
by partition/hardware). Tell apart via `hostname` or whether `$SLURM_JOB_ID`
is set. A hostname matching neither (a lab's own login/analysis node, e.g.
`holybioinf`) **is not automatically compute** — check `account.md`'s
"Private/dedicated nodes" or ask.

## Before any cluster work
**Read the `cannoncluster` skill before any Slurm command, `module` load,
allocation, job script, quota/storage decision, data transfer, or
environment setup** — not only when it surfaces on its own. These must hold
even if the skill never loads:
- **Unattended work or anything that must survive SSH disconnect goes
  through `sbatch`.** Never background it in a `salloc` via
  `nohup`/`setsid`/`&` — that orphans a shell-attached allocation instead of
  submitting a real batch job, and still dies when the allocation expires.
  `salloc` is for brief, attended interactive/debug work only.
- **A job ID is not a running job.** `sbatch` returning / `squeue` showing
  it queued isn't progress — check once with `scontrol show job <id>`'s
  `Reason`/`StartTime` (see skill's `references/partitions.md`).
- **Never guess per-partition resource limits.** Set `-t`/`--mem`/`-c`/`--gpus`
  from the official tables (Cannon
  https://docs.rc.fas.harvard.edu/kb/running-jobs/.md#Slurm_Partitions ·
  FASSE https://docs.rc.fas.harvard.edu/kb/fasse/.md#SLURM_and_Partitions) —
  sized to the workload, since a maintenance reservation can defer a job
  that fits under the ceiling anyway (`references/partitions.md`).
- **Never guess this account's default partition or storage paths** — read
  `~/.claude/account.md`.

## Git
**Default to branch → commit → push → open a PR** for any repo with a
remote; never commit to `main`/`master` unless I say to skip (e.g. a solo
scratch repo). Mechanics: skill's `references/git-on-cannon.md`.

## Environments and shell hygiene
- **Don't set up an environment or install software from memory** — follow
  FASRC's page for the language in use (skill lists per-language + Lmod
  entry points). Manager choice (conda/mamba vs. `uv`/venv) is per-account:
  check `account.md` for a standing mandate; absent one, ask.
- **Keep `conda init`/`source activate` out of `~/.bashrc`/`~/.bash_profile`**
  — it reorders `PATH` for every shell including batch jobs, so `sbatch`
  scripts silently run in the wrong environment. (Adding one binary to
  `PATH`, e.g. FASRC's Juliaup installer, is fine — activating an
  environment is not.)

## This account's own gates
**The managed tier gates nothing** (deny-only — a managed `ask` is unusable
by a non-interactive run). Everything FASRC permits a human to do is left to
my own settings. Always ask first:
- Any package install — show me what's being installed.
- `git push` to `main`/`master`, or any `--force`/`--force-with-lease`.
- `rm -rf`, `chmod`/`chown`, any `curl`/`wget` invocation (piped or not).
- Data movement off-cluster: `ssh`, `scp`, `rsync`, `globus`, `rclone`.
  (`ssh` to a compute node running my own job is a documented workflow —
  approve and move on, not an exception.)
- `apptainer`/`singularity` `exec`/`run` — can bind-mount host paths and run
  arbitrary code beyond what the command text shows.
- Network tools: `nc`/`ncat`/`netcat`, `telnet`, `ftp`, `sshpass`.

These are preferences, not policy — I may lift any of them under my own
automation; none is a security boundary.

One rule managed doesn't cover: **never use `~/.git-credentials` or a global
git credential helper** (`store`/`cache`/etc.), even if configured — reserved
for my interactive shell use. Authenticate each git operation explicitly (PAT
from a dedicated store, passed inline) per the skill's
`references/claude-code-github-pat-setup.md`.

## Workspace hygiene
FASRC storage is shared and quota-capped — clutter eats a lab-wide quota and
degrades shared performance (skill's `references/filesystems.md`,
`references/gotchas.md`). Applies to `$HOME` and any project tree, not just
scratch tiers.
- Don't leave stray files: scratch scripts, test files, editor config
  (`.vscode/`, `.idea/`), rc files, misplaced job logs. Clean up before
  ending a task, or put them under a path the project already uses (e.g.
  `logs/`) and say so.
- Know where output lands before running a command (`-o`/`-e` in `sbatch`,
  redirects in `nohup`, output-dir args) — don't let it default to wherever
  the shell is `cd`'d.
