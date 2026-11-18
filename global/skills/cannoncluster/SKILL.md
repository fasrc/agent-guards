---
name: cannoncluster
description: How to work productively on the FAS RC Cannon cluster at Harvard. Covers SLURM job submission and partition selection (salloc/sbatch/srun), FASRC storage-tier and quota awareness (home, /n/holylabs, /n/netscratch, and paid tiers), the login-vs-compute distinction, common cluster gotchas (default 100 MB mem, mandatory `-t`, requeue partitions, PYTHONPATH leaks), disconnect-resilient long-running jobs, module loading, and git/GitHub workflows on the cluster. Use this skill whenever the user is working with any SLURM commands, FAS RC / Cannon paths, `module load` / Lmod, allocation requests, running anything heavier than light editing, or any git/GitHub operation (branching, committing, pushing, opening a PR, `gh` commands) in a repository on Cannon/FASSE storage — even a pure editing task with no SLURM component — even if they don't explicitly mention "Cannon" or "FAS RC."
---

# Working on the FAS RC Cannon cluster

You're helping a user on FAS RC Cannon, Harvard's general-purpose
research cluster. The hard rules to internalize: **never run real
work on a login node**, **always know your filesystem quotas before
writing**, and **assume nothing about defaults** — Cannon's defaults
are minimal and will silently fail jobs.

This skill is action-oriented: jump to the section that matches the
task. Bundled scripts are in `scripts/`, deeper reference material in
`references/`.

## Where am I? (always do this first)

Before suggesting any heavy work, get oriented:

```bash
hostname                                    # *login* = login node
echo "JOB=$SLURM_JOB_ID  CPUS=$SLURM_CPUS_ON_NODE"   # set → in alloc
id -Gn $USER                                # group memberships
spart                                       # partitions you can use
```

If `hostname` matches `*login*` and there's no `$SLURM_JOB_ID`, you're
on a **login node** — fine for editing, git, `module avail`, small
Python imports, but never for sustained CPU work or anything multi-core.
Move to compute via `salloc` or `sbatch` before doing real work.

**If `hostname` matches neither `*login*` nor a compute-node pattern,
and `$SLURM_JOB_ID` is unset, treat this as undefined, not compute.**
This is the signature of a lab's own private/dedicated login or
analysis node (e.g. `holybioinf`), which the shared-cluster test was
never designed to catch. Check `~/.claude/account.md`'s "Private/
dedicated nodes" section for a resolved posture; if the host isn't
listed there, ask the user directly before doing anything beyond
read-only inspection — don't assume login-node leniency or
compute-node freedom just because neither test fired.

**FASSE check**: if `id -Gn $USER` includes `fasse_users`, the account
also has access to FASSE — a physically separate Level-3 cluster for
sensitive data (see https://docs.rc.fas.harvard.edu/kb/fasse/.md). If
`hostname` ever indicates a FASSE node, treat it as a different
environment: don't assume this skill's Cannon defaults (partitions,
general internet egress) carry over unmodified, and never move data
between FASSE and Cannon. Open OnDemand access also works differently
there — see
https://docs.rc.fas.harvard.edu/kb/fasse/.md#Open_OnDemand_OOD_Access. If
the account isn't in `fasse_users`, none of this applies — skip it.

## Choosing how to launch a job

| Situation | Use |
|---|---|
| Quick interactive work, debugging, short sims  | `salloc` (dies after ~1 hr idle) |
| Long-running but interactive (Jupyter, tmux)   | OOD Remote Desktop ([rcood.rc.fas.harvard.edu](https://rcood.rc.fas.harvard.edu), needs FASRC VPN) |
| Long training run / large processing job, batch, or anything that must survive disconnect | `sbatch` — **never** background it under `salloc` with `nohup`/`setsid`/`&` |
| Many parameter variants                        | `sbatch --array=1-N` |

### `salloc` patterns

```bash
# CPU debug
salloc -p test -c 4 --mem=16G -t 2:00:00

# CPU production (sapphire is MPI-friendly, big-mem)
salloc -p sapphire -c 16 --mem=64G -t 8:00:00

# GPU (always pass the time, always set memory)
salloc -p gpu --gpus=1 -c 16 --mem=120G -t 4:00:00
```

These core/mem/time values are minimum illustrative starting points,
not partition maximums — size them to the actual workflow. See
[`references/partitions.md`](references/partitions.md) for each
partition's real per-node limits.

### Choosing a partition

Check this project's `CLAUDE.md` first — if it sets a default partition
for this project's jobs (see its "Follows global guidance" section),
that takes precedence. Otherwise, check this account's
`~/.claude/account.md` "Default partition" field — it records whether a
privileged/lab-owned partition exists and whether this account prefers
it for routine jobs (not a universal preference — some labs reserve
theirs for priority work instead, so don't assume it without checking).
Otherwise see [`references/partitions.md`](references/partitions.md)
for the public partition decision tree (common ones: `sapphire`,
`shared`, `gpu`, `gpu_h200`, `gpu_test`, `test`, `serial_requeue`,
`gpu_requeue`).
That reference is a quick-decision aid, not the source of truth — for
exact, current time/mem/GPU limits per partition, check the official
tables (Cannon:
https://docs.rc.fas.harvard.edu/kb/running-jobs/.md#Slurm_Partitions;
FASSE, if applicable to this account:
https://docs.rc.fas.harvard.edu/kb/fasse/.md#SLURM_and_Partitions) — and
check `sinfo -T` for an upcoming maintenance reservation, since the
ceiling alone isn't sufficient (see `references/partitions.md`).

### `sbatch` boilerplate

The reliable starting template — fill in and modify, never start blank:

```bash
#!/bin/bash
#SBATCH -J jobname
#SBATCH -p PARTITION                # never default — check this project's CLAUDE.md first, else see references/partitions.md
#SBATCH -c 2                        # minimum illustrative value — size to the workflow
#SBATCH --mem=4G                    # default is 100 MB; jobs WILL die without this — minimum illustrative value
#SBATCH --gpus=1                    # remove if CPU-only
#SBATCH -t 1:00:00                  # D-HH:MM:SS — MANDATORY, no default — minimum illustrative value
#SBATCH -o logs/slurm-%j.out
#SBATCH -e logs/slurm-%j.err
#SBATCH --open-mode=append          # safe under requeue partitions
#SBATCH --mail-type=END,FAIL

module load python/3.10.9-fasrc01
export OMP_NUM_THREADS=$SLURM_CPUS_PER_TASK

python myscript.py ...
```

Never fill in a partition's max limits as the example/starting values —
keep templates minimal and let the actual workflow dictate scale-up.
Ready-to-edit copies live at
[`templates/gpujob.sbatch`](templates/gpujob.sbatch) and
[`templates/cpujob.sbatch`](templates/cpujob.sbatch). For GPU specifics
(specific A100 80 GB, MIG, multi-GPU) see
[`references/partitions.md`](references/partitions.md).

## Filesystems — where to write what

Cannon offers several FASRC storage tiers with **different retention
and quota policies**
(https://docs.rc.fas.harvard.edu/kb/data-storage-workflow-rdm/.md), and
the wrong choice causes either lost work or group-wide quota
lockouts. The decisions:

| Where | When |
|---|---|
| `~/` (Home Directory, 100 GiB fixed)    | Code, dotfiles, venvs, small notebooks. Backed up daily. |
| `/n/holylabs/<lab>/` (Lab Directory)    | Permanent small group tier (4 TiB total, free). For curated reference data. |
| **`/n/netscratch/<lab>/`**              | **Default for new derived data.** 50 TiB, no backup, **90-day sliding purge** of idle files. |
| `/scratch` (per-node)                   | Per-job fast local scratch. Wiped between jobs. |
| `$TMPDIR`                               | Per-job temp, auto-cleaned. |
| Paid tiers (Compute/Lab/Long-term Storage, Tape, FASSE) | If the lab has purchased one — ask the PI. |

Paid-tier naming reflects FASRC's in-progress Storage Modernization
Initiative — see
[`references/filesystems.md`](references/filesystems.md#storage-modernization-initiative-in-progress)
for status and which tiers are unaffected.

**Default new outputs to `/n/netscratch/<their lab>/`** unless the user
specifies otherwise. It's fast, has room, and won't get them in trouble.
To keep something past 90 days, **migrate it** to `/n/holylabs/<lab>/`,
or the lab's paid Lab/Long-term Storage allocation if it has one — do
not `touch` files to reset their purge clock. Per FASRC policy
(https://docs.rc.fas.harvard.edu/kb/policy-scratch/.md), resetting
timestamps to dodge the purge after the fact is filesystem abuse and
can trigger administrative action.

**Check the account's `~/.claude/account.md` and this project's
`CLAUDE.md` first** — `account.md`'s "Storage defaults" field records
this lab's default output path and whether it has a paid storage tier
(not a universal fact — resolved per account/lab); a project's own
`CLAUDE.md` "Outputs / derived data" section is the more specific
override when both exist. See
[`references/filesystems.md`](references/filesystems.md#how-to-choose)
for the exact precedence and examples.

Don't scatter job logs/scratch output into a project's working tree —
route to `logs/` or a scratch tier; see the account's `CLAUDE.md`
"Workspace Hygiene" section.

### Always check quota before a >GB write

```bash
scripts/check_quota.sh                       # this skill's helper: home + every group's holylabs/netscratch quota
scripts/check_quota.sh /n/lab_storage/pi_lab # also check group quota on an additional (e.g. paid) tier
```

Both wrap FASRC's documented `quota` command
(https://docs.rc.fas.harvard.edu/kb/checking-quota-and-usage/.md), which
covers home, `/n/holylabs`, `/n/netscratch`, and any paid tier a lab
has purchased in one tool
(https://docs.rc.fas.harvard.edu/kb/data-storage-workflow-rdm/.md lists
the tiers themselves).

Quota errors come back as cryptic write failures, not clear errors —
checking up-front saves an afternoon. If a group is near cap, say so
and recommend the netscratch route.

More detail in [`references/filesystems.md`](references/filesystems.md).

## Moving data off Cannon

For a handful of files to a known remote host, `scp`/`rsync` are fine
(always confirm before running — both are gated by the managed tier's
`managed-settings.json`). For anything larger, or transfers to external
collaborators/cloud storage, prefer purpose-built tools instead:

| Situation | Use |
|---|---|
| Sharing large datasets with external collaborators (no FASRC account needed) | Globus — https://docs.rc.fas.harvard.edu/kb/globus-file-transfer/.md |
| Syncing to/from cloud storage (Google Drive, S3, etc.) | `rclone` — https://docs.rc.fas.harvard.edu/kb/rclone/.md |
| A few files to a host you already `ssh` to | `scp`/`rsync` |

Both Globus and `rclone` transfers still move data off Cannon, so
treat them like any other Approval Gate — confirm destination and data
classification first. **Never** transfer FASSE (Level 3) data through
any of these to Cannon or beyond — see the FASSE note above.

## Long jobs must go through `sbatch` — never background them under `salloc` (very important on Cannon)

A `salloc` interactive shell dies when the SSH session closes or the
allocation expires, and takes everything running inside it down with
it. **Never work around this by backgrounding a long job with
`nohup`/`setsid`/a bare `&` inside a `salloc`** — that orphans the
process outside SLURM's normal job accounting, monitoring (`squeue`,
`sacct`), and cancellation (`scancel`), and it still dies the instant
the allocation ends.

For any long training run or large processing job — anything that
needs to outlive an interactive shell — **submit it with `sbatch`**
instead. It's fully detached from any shell from the start, survives
SSH disconnect by design, and gets proper SLURM job accounting. Start
from the templates in `templates/`.

Before monitoring anything manually, check whether Slurm can just tell
you: `sbatch --wait ...` blocks until the job exits (only worth it for
jobs short enough to block the session on — for anything longer,
don't), `--dependency=afterok:<jobid>` chains a follow-up job with no
polling at all, and `--mail-type=END` (already in the boilerplate
above) emails on completion. Reach for manual `squeue`/`scontrol`
checks only when none of these fit.

Monitor a submitted job from any fresh shell:

```bash
squeue -u $USER                                        # job state
scontrol show job <jobid>                              # read Reason + StartTime —
                                                        # a job ID isn't a running job
tail -f logs/slurm-<jobid>.out                         # live output
sacct -j <jobid> --format=JobID,State,Elapsed,MaxRSS   # after it finishes —
                                                        # accounting DB, not rate-limited
                                                        # like squeue/scontrol above
```

A job ID in `squeue` only means the request was accepted — not that
it's progressing normally. `scontrol show job <jobid>`'s `Reason` and
`StartTime` fields are what actually confirm that (named explicitly in
FASRC's own running-jobs doc:
https://docs.rc.fas.harvard.edu/kb/running-jobs/.md).
`Reason=ReqNodeNotAvail` or `Reason=Reserved_for_maintenance` combined
with `StartTime=Unknown` or a `StartTime` days out means the job has
been deferred past a maintenance reservation (see
`references/partitions.md`), not that it's waiting out a normal queue.
If that's the cause and it's walltime-driven, fix it in place:
`scontrol update jobid=<jobid> TimeLimit=-<N>` shrinks the pending
job's walltime without touching anything else. A non-admin user can
decrease — but not increase — their own pending job's `TimeLimit`
(generic Slurm behavior, not an FASRC policy:
https://slurm.schedmd.com/scontrol.html). **Don't cancel and resubmit
instead** — a fresh `sbatch` just re-reads the identical `#SBATCH -t`
in the script and reproduces the same deferral, burning a retry for
nothing.

Check these **once per shell**, not in a loop — including the
`scontrol show job` check above, which is a single post-submission
read, not a recheck loop. In particular, never wrap the `squeue` check
above in a `while`/`until <check>; do sleep N; done` loop — that's the
generic "wait on a condition" pattern Claude Code's own tool docs
suggest, and it hammers the shared scheduler. FASRC asks for a
10-minute polling cadence with once per minute as an absolute cutoff
(see `references/gotchas.md`); check once, then stop and tell the user
when to check back, or ask before checking again.

## Common gotchas

These bite everyone at least once. Always check for them when a
user's job/script "isn't working" on Cannon:

1. **`-t` is mandatory.** SLURM has *no default* runtime. Forgetting
   it produces a confusing error. Always pass `--time=...`.

2. **Default memory is 100 MB.** Always set `--mem` explicitly, or
   the OOM killer will reach for `python` halfway through.

3. **Default partition is `serial_requeue`.** Jobs there can be
   requeued mid-run. Either pick a partition with `-p`, or write
   idempotent code and use `--open-mode=append`.

4. **Login vs compute confusion.** A user reporting "my code is slow"
   on a login node has misdiagnosed the problem; move them to compute
   first.

5. **`PYTHONPATH` leaks into venvs and conda envs.** A `PYTHONPATH`
   set in `~/.bashrc` is *prepended* to every Python invocation,
   including inside a freshly-activated venv/conda env. Symptom:
   "I just installed package X, but Python imports an old version
   from somewhere else." Fix:

   ```bash
   echo $PYTHONPATH       # is this set?
   unset PYTHONPATH       # before activating the venv
   ```

   Or audit `~/.bashrc` and remove the leak permanently.

6. **`sbatch` snapshots env at submit time** but reads scripts/files
   from disk at run time. Editing a script between submit and start
   *does* take effect; changing `export FOO=...` in your shell *does
   not*.

7. **Idle `salloc` dies after ~1 hour.** For multi-hour interactive
   work, use Open OnDemand instead.

8. **Quota errors are cryptic.** When `cp`/`tar`/`rsync` fails
   weirdly on a Cannon write, *first* check quotas, not the script.

9. **Fairshare is lab-scoped.** Big jobs burn fairshare for everyone
   in the user's group; flag if a planned job would consume substantial
   compute.

10. **Don't bypass safety hooks.** `git commit --no-verify`, `pip
    install --break-system-packages`, etc., are not solutions —
    they're symptom-suppressors. Diagnose root cause.

More edge cases in [`references/gotchas.md`](references/gotchas.md). For
code/resource efficiency, thread-count env vars, and `scrontab` guidance,
see [`references/performance.md`](references/performance.md).

## Modules and environments

**Don't set up an environment or install software from memory — follow
FASRC's page for the language actually in use.** These pages are the
authoritative procedure; this section only covers what they don't:

| Language / tool | FASRC page |
|---|---|
| general overview | https://docs.rc.fas.harvard.edu/kb/installing-software-yourself/.md |
| Lmod / modules | https://docs.rc.fas.harvard.edu/kb/modules-intro/.md |
| Python | https://docs.rc.fas.harvard.edu/kb/python-package-installation/.md |
| R / RStudio | https://docs.rc.fas.harvard.edu/kb/r-packages/.md (parallel: https://docs.rc.fas.harvard.edu/kb/r-parallel/.md) |
| Julia | https://docs.rc.fas.harvard.edu/kb/julia/.md |
| MATLAB | https://docs.rc.fas.harvard.edu/kb/matlab/.md |
| Stata | https://docs.rc.fas.harvard.edu/kb/stata-on-cluster/.md |
| containers | https://docs.rc.fas.harvard.edu/kb/containers/.md |

Cannon uses Lmod (`module avail`, `module load X`). **Check the
account's `~/.claude/account.md` and this project's `CLAUDE.md`
first** — some accounts mandate a specific env manager (e.g. a
*vanilla mamba env only*: `module load python`, then `mamba create`,
never venv/uv/bare pip/base/miniforge/anaconda), and a project may
instead mandate its own convention (a specific `environment.yml`,
`pyproject.toml`, or container) via its "Follows global guidance"
section. A project's own convention takes precedence over both the
account default and this skill's ask-the-user fallback below.

### Every Bash tool call is a fresh shell

**Nothing you do to the shell persists into the next tool call.** Not
`module load`, not `conda activate`/`source activate`, not `source`, not
`export`, not `cd`, not an alias or shell function. Each invocation
starts clean.

This is the single most common way environment work silently goes wrong
here: `mamba create` in one call, `source activate` in a second, and
`mamba install` in a third *looks* fine — every command exits 0 — but the
third one installs into whatever environment was active by default, not
the one you just made. Nothing errors; the packages land in the wrong
place.

**So chain setup and use in one invocation with `&&`.** Inside an
`sbatch` script this doesn't apply — a batch script is one shell — which
is why the templates in `templates/` can put `module load` on its own
line.

```bash
# right: one call
module load python && mamba activate <project> && python analysis.py

# wrong: three calls — the activation is gone by the third
module load python
mamba activate <project>
python analysis.py        # runs against the wrong interpreter
```

Absent an account-specific mandate, **ask the user which they'd
prefer** — stick with conda/mamba or switch to uv — rather than
picking for them; both are fully supported:

```bash
# uv-managed venv (fast, modern, recommended unless the account's
# CLAUDE.md says otherwise or they have existing conda investments)
uv venv ~/.venvs/<project> --python 3.12 \
  && source ~/.venvs/<project>/bin/activate \
  && uv pip install ...

# conda/mamba (use if the account already uses conda envs, or their
# CLAUDE.md mandates it)
module load python \
  && mamba create -y -n <project> python=3.12 pip wheel \
  && source activate <project> \
  && mamba install -y ...
```

After activation, **always check** `echo $PYTHONPATH` (see gotcha 5) —
in the same invocation, for the reason above.

### conda/mamba hygiene on FASRC

- **Keep `~/.condarc` empty or absent**, so channels resolve to
  `conda-forge` and never `conda`/`defaults`. FASRC blocks
  `repo.anaconda.com` at the network level for licensing reasons, so a
  `defaults` channel fails outright rather than degrading. This applies
  whenever conda/mamba is the package manager, including for non-Python
  software (this skill's own `gh` recipe in
  [`references/claude-code-github-pat-setup.md`](references/claude-code-github-pat-setup.md)
  installs a Go binary that way). FASRC's Python build is Miniforge3 with
  `conda-forge` already set as the default channel.
- **Keep `conda init`/`source activate` out of `~/.bashrc` and
  `~/.bash_profile`** — the account's `CLAUDE.md` carries this as a hard
  rule. If a `conda initialize` block is already there, delete everything
  between the two `conda initialize` markers.
- **Create environments in an interactive session, not on a login node**
  (`salloc` first) — installs are heavy enough to matter.
- **Don't site environments in `$HOME`.** FASRC notes home has "very low
  performance" for this; use a lab share, which also lets labmates share
  the environment. See
  [`references/filesystems.md`](references/filesystems.md#how-to-choose).

## Git and GitHub workflows on Cannon and FASSE

Cluster-side `git` work is one of Claude's strongest contributions —
many cluster users only do this on their laptop. Setup differs by
cluster: **Cannon prefers SSH; FASSE doesn't allow SSH to GitHub at
all and requires HTTPS with a personal access token instead** (plus a
proxy if external repos aren't reachable). See
[`references/git-on-cannon.md`](references/git-on-cannon.md) for the
full setup for both, common `gh` commands, and review checklists.

**Claude Code sandbox gotcha**: even on Cannon where SSH is normally
fine, this agent's Bash sandbox blocks `~/.ssh` access in a way that
usually makes SSH-based push/pull/fetch unworkable from inside a
Claude Code session, regardless of approving the sandbox-bypass
prompt. Local git ops (status/diff/log/add/commit/branch) are
unaffected. For push/PR against a protected repo, either switch to
HTTPS+PAT (see the reference doc) or have the human do that one step
outside the session. Full detail in
[`references/git-on-cannon.md`](references/git-on-cannon.md#claude-code-sandbox-gotcha-read-this-first).

Patterns that work well on the cluster:
- `gh pr checkout <N>` to test a teammate's branch in a real cluster
  environment (closer to production than their laptop)
- Long edit/test/commit loops via tmux or OOD so the session survives
- Default to a feature branch + PR for any change — don't commit
  directly to `main`/`master` unless the user explicitly says to skip
  the PR step (see
  [`references/git-on-cannon.md`](references/git-on-cannon.md#default-workflow-branch--pr-not-direct-commits-to-main))
- Always confirm before push/force-push/history-rewrite — those need
  explicit user authorization
- For branch naming, commit-message conventions, or required checks
  beyond this generic branch+PR default, check the project's own
  `CLAUDE.md` "Working in this repository" section first — it's the
  documented place for project-specific git conventions.

## Verifying a guardrail deployment

Before trusting this skill's or `global/CLAUDE.md`'s guardrails on a new
or changed account — new account setup, a `global/*` template change, or
after a `settings.json` merge — run the deterministic checks in
[`references/testing.md`](references/testing.md): settings-merge
idempotency, false-positive friction on routine git/module commands, the
two git hooks' edge cases, and known drift/override regressions. It's
scoped to what's actually verifiable (config structure and hook scripts),
not the prose guidance itself.

## Bundled scripts

Available under `scripts/`:

| Script | What it does |
|---|---|
| `check_quota.sh`         | Shows home + per-group quota (holylabs, netscratch, and optionally a lab's paid storage tier) via the documented `quota` command. Run **before** large writes. |
| `tally_claude_users.sh`  | Permission-aware tally of `~/.claude` directories across `/n/home??/`. Diagnostic / curiosity. Demonstrates the right pattern for "absent vs unreadable" cluster scans. |

Run any of them directly: `scripts/check_quota.sh`. They have no
dependencies beyond a normal Cannon shell.

## When you're not sure

- Authoritative source: `https://docs.rc.fas.harvard.edu/`
- Status / outages: `https://status.rc.fas.harvard.edu`
- Maintenance schedule: `https://www.rc.fas.harvard.edu/maintenance/`
- Account portal: `https://portal.rc.fas.harvard.edu`
- OOD: `https://rcood.rc.fas.harvard.edu` — needs the FASRC VPN
  (`https://vpn.rc.fas.harvard.edu`, Cisco AnyConnect, realm `@fasrc`).
  OOD app docs: `https://docs.rc.fas.harvard.edu/kb/category/ood/`
- **On FASSE**, OOD access works differently:
  `https://docs.rc.fas.harvard.edu/kb/fasse/.md#Open_OnDemand_OOD_Access`
- User responsibilities / AUP:
  `https://docs.rc.fas.harvard.edu/kb/responsibilities/.md`
- AI/ML work: `https://docs.rc.fas.harvard.edu/kb/fasrc-ai-facilitation/`

**Tip**: appending `.md` to any `docs.rc.fas.harvard.edu` KB page URL
(e.g. `https://docs.rc.fas.harvard.edu/kb/fasse/.md`) returns the raw
markdown source (`Content-Type: text/markdown`, with title/date/url
frontmatter) instead of the rendered HTML page — smaller, cleaner, and
more reliable to fetch/parse than converting the HTML.

If something on the cluster is genuinely broken (not a user-config
issue), `rchelp@rc.fas.harvard.edu` is the support address.
