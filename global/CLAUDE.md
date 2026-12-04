# HMS O2 — account standard for unprivileged accounts

> Fixed, identical for every unprivileged O2 account — no placeholders.
> Account facts live in the imported `~/.claude/account.md`; project
> exceptions live in that project's own `CLAUDE.md`. **O2 cluster policy
> is not in this file** — the managed tier (`/etc/claude-code/CLAUDE.md`)
> loads first and can't be excluded: login-node limits, Slurm cadence, job
> pacing, scratch purge, AUP/DUA, permission semantics,
> untrusted-content handling are all managed-tier content. This file carries
> only what managed can't know or shouldn't impose: account facts, job
> mechanics, shared-storage scan etiquette, personal workflow preferences.

Resolved identity and defaults import automatically via
@~/.claude/account.md (template: `global/account.md`). If missing, has an
unresolved "run `...`" placeholder, or a fact may be stale, **invoke the
`account-setup` skill first** — it also resolves the lab-group placeholder in
`~/.claude/settings.local.json`. Never resolve account facts into this file.
If `account.md`'s **Managed tier present** reads `no`, O2 policy is **not**
loaded this session — say so before doing cluster work.

## Where am I?
O2 login nodes: `loginNN`; transfer nodes: `transferNN`. Compute:
`compute-<x>-NN-NNN` (varies by partition/hardware). Tell apart via `hostname`
or whether `$SLURM_JOB_ID` is set. A hostname matching none of these (a lab's
own analysis node) **is not automatically compute** — check `account.md`'s
"Private/dedicated nodes" or ask.

## Login nodes and shared storage — keep scans small
O2 home, lab (`/n/groups`, `/n/data1`, `/n/data2`) and scratch storage are
network filesystems. **Every file or directory you touch — even with
`stat`/`ls` — is cached in the login node's shared memory**, and large scans
fill that cache, push the node into swap, and slow logins for everyone. These
rules bind your built-in search/glob/read tools as much as shell commands.
On a login node (`loginNN`, no `$SLURM_JOB_ID`):
- Work inside the current project directory. **Never search, list, or index
  `$HOME`, `/`, `/n/groups`, `/n/data1`, `/n/data2`, `/n/scratch`, or a whole
  lab directory.** Ask before any recursive operation outside the project;
  if you can't ask, don't.
- **Never walk `.snapshot` directories.** They're hidden from listings but
  reachable by name and hold full historical copies of the tree. To recover
  a file, ask which one and copy only that file.
- List files with `git ls-files` or `rg --files` (they honor ignore files);
  give every search an explicit narrow path and a depth limit. No `ls -R`,
  no `find` without `-maxdepth`, no `du` on large trees — use `quota-v2`.
- **At most one agent per user on a login node**; no parallel subagent
  searches over large trees.
- No file watchers, dev servers, `--watch` modes, Jupyter, or other
  long-lived background processes on login nodes — use Open OnDemand
  (https://o2portal.rc.hms.harvard.edu) or a Slurm job.
- Anything that needs to read many files (indexing, bulk `grep`, checksums,
  dataset inspection) goes in a Slurm job, not on a login node.

## Before any cluster work
**Read the `o2cluster` skill before any Slurm command, `module` load,
allocation, job script, quota/storage decision, data transfer, or
environment setup** — not only when it surfaces on its own. These must hold
even if the skill never loads:
- **Unattended work or anything that must survive SSH disconnect goes
  through `sbatch`.** Never background it in an interactive `srun --pty`
  session via `nohup`/`setsid`/`&` — that orphans a shell-attached allocation
  instead of submitting a real batch job, and still dies when the allocation
  expires. Interactive sessions are for brief, attended work only.
- **A job ID is not a running job.** `sbatch` returning / `squeue` showing
  it queued isn't progress — check once with `scontrol show job <id>`'s
  `Reason`/`StartTime`.
- **Never guess per-partition resource limits.** Set `-t`/`--mem`/`-c`/`--gres`
  from O2's partition docs (via llms.txt) — sized to the workload, since a
  maintenance reservation can defer a job that fits under the ceiling
  anyway.
- **Never guess this account's default partition or storage paths** — read
  `~/.claude/account.md`.

## Git
**Default to branch → commit → push → open a PR** for any repo with a
remote; never commit to `main`/`master` unless I say to skip (e.g. a solo
scratch repo). Mechanics: skill's `references/git-on-o2.md`.

## Environments and shell hygiene
- **Don't set up an environment or install software from memory** — follow
  O2's docs for the language in use (via llms.txt; check `module spider`
  first). Manager choice (conda/mamba vs. `uv`/venv) is per-account:
  check `account.md` for a standing mandate; absent one, ask.
- **Keep `conda init`/`source activate` out of `~/.bashrc`/`~/.bash_profile`**
  — it reorders `PATH` for every shell including batch jobs, so `sbatch`
  scripts silently run in the wrong environment. (Adding one binary to
  `PATH` is fine — activating an environment is not.)

## This account's own gates
**The managed tier gates nothing** (deny-only — a managed `ask` is unusable
by a non-interactive run). Everything HMS RC permits a human to do is left to
my own settings. Always ask first:
- Any package install — show me what's being installed.
- `git push` to `main`/`master`, or any `--force`/`--force-with-lease`.
- `rm -rf`, `chmod`/`chown`, any `curl`/`wget` invocation (piped or not).
- Data movement off-cluster: `ssh`, `scp`, `rsync`, `globus`, `rclone`.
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
O2 storage is shared and quota-capped — clutter eats a lab-wide quota and
degrades shared performance. Applies to `$HOME` and any project tree, not just
scratch tiers.
- Don't leave stray files: scratch scripts, test files, editor config
  (`.vscode/`, `.idea/`), rc files, misplaced job logs. Clean up before
  ending a task, or put them under a path the project already uses (e.g.
  `logs/`) and say so.
- Know where output lands before running a command (`-o`/`-e` in `sbatch`,
  redirects in `nohup`, output-dir args) — don't let it default to wherever
  the shell is `cd`'d.
- In large repos use `git status -uno`, and keep data out of git working
  trees. If a project lacks a `.ignore` excluding data, environments,
  `node_modules/` and results, suggest one.
- Before finishing, point out my own stale processes (VS Code servers,
  language servers, old agent sessions — `ps -u $USER`) and offer to end
  them.
