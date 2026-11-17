# Cannon gotchas — extended catalogue

The big ones are in `SKILL.md`. This is the long tail — things that
have bitten real users on Cannon and are worth checking when something
"isn't working."

## Job submission

- **No default runtime.** `-t` is mandatory. Forgetting it produces
  a confusing error. Always `--time=H:MM:SS` or `D-HH:MM:SS`.
- **Default memory is 100 MB.** Always set `--mem` (or `--mem-per-cpu`
  for MPI). The OOM killer ignoring your numpy arrays is the symptom.
  If a job already has `--mem` set and still gets OOM-killed, its
  reported `MaxRSS` is capped at that ceiling, not a measurement of
  what it needed — see `references/performance.md`'s "Resource sizing"
  section before picking a new value.
- **`-J` matters.** Set a meaningful job name (`-J relxill_grid`) so
  `squeue -u $USER` is readable.
- **Default partition is `serial_requeue`.** Jobs there can be
  preempted and requeued. Use `--open-mode=append` and write
  idempotent code, or pick a non-requeue partition.
- **A walltime under the ceiling can still silently hit maintenance.**
  `sbatch` succeeding and `squeue` showing the job queued don't rule out
  a scheduled maintenance reservation deferring it past the window. See
  `references/partitions.md`.
- **A job ID isn't proof the job is progressing.** `sbatch` succeeding
  and `squeue` showing it queued look identical whether it's a normal
  wait or a maintenance-driven deferral. Named failure mode: reporting
  success off the job ID/`squeue` row alone instead of a single
  `scontrol show job <id>` check of `Reason`/`StartTime`
  (`Reason=ReqNodeNotAvail`/`Reserved_for_maintenance` +
  `StartTime=Unknown`/far-future = deferred). If walltime-driven,
  shrink `TimeLimit` in place (`scontrol update jobid=<id>
  TimeLimit=-<N>` — a non-admin can decrease but not increase their own
  pending job's `TimeLimit`); don't `scancel` and resubmit, which just
  re-reads the same stale script and reproduces the deferral. See
  `references/partitions.md`.
- **`#SBATCH` lines must precede all code.** Once any non-`#SBATCH`
  shell line appears, SLURM stops parsing directives — quietly.
- **`sbatch` snapshots env at submit time** but reads scripts at run
  time. Editing the script between submit and start *does* take
  effect; `export FOO=...` in your shell *does not*.
- **Array job indexing**: `#SBATCH --array=1-30` then `$SLURM_ARRAY_TASK_ID`.
  Max array size is 10,000 (cluster-wide enforced).
- **Job-step limit**: 40,000 steps per job. Unlikely to hit unless
  you `srun` in a tight loop.
- **MPI**: `srun -n $SLURM_NTASKS --mpi=pmix ./prog` after loading an
  openmpi module. Do not use `mpirun` directly.

## Allocations and connections

- **Idle `salloc` dies after ~1 hour.** Use Open OnDemand for long
  interactive sessions.
- **SSH disconnect kills `salloc` + everything under it.** Don't work
  around this by backgrounding a job with `nohup`/`setsid`/`&` inside
  the `salloc` — submit it with `sbatch` instead, which survives
  disconnect by design and gets real SLURM job accounting. See
  `SKILL.md`'s "Long jobs must go through `sbatch`" section.
- **`scancel` is your friend** — orphaned jobs accumulate; check
  `squeue -u $USER` periodically.
- **The login/compute hostname test has an undefined third case.** A
  lab's own private/dedicated login or analysis node (e.g.
  `holybioinf`) matches neither `*login*` nor a compute-node pattern,
  and has no `$SLURM_JOB_ID`. Named failure mode: treating "neither
  test fired" as "must be compute, no restrictions apply" instead of
  recognizing it as inconclusive. Check `account.md` for a resolved
  posture for that host, or ask the user — don't guess.
- **Don't hammer the Slurm controller.** `squeue`/`sinfo`/`scontrol`/
  `lsload`/`showq` at a 10-minute cadence, with once per minute as an
  absolute floor — no polling loops, no repeated calls faster than that.
  The authority is FASRC's own cluster-customs page, not this file or
  the account's `CLAUDE.md`:
  https://docs.rc.fas.harvard.edu/kb/responsibilities/.md, §"Don't
  bother the scheduler too frequently – Slurm Poll" — *"Optimally, one
  can poll Slurm using these commands once every 10 minutes or so with
  an absolute cutoff at once every minute."* Follow the 10-minute
  recommendation; the 1-minute cutoff marks a violation, not a target.
  Named failure mode: a `while`/`until <check>; do sleep N; done` loop
  around any of these — the generic "wait on a condition" shape Claude
  Code's own Bash tool docs suggest, written with no idea it's pointing
  at a shared scheduler. "Periodically" above means the 10-minute
  cadence, not a watch loop. `sacct` reads `slurmdbd` (the accounting
  database), not `slurmctld` (the live controller), so it's outside the
  10-minute cadence — but the same page caps it at once per minute, so
  it isn't a free pass to poll in a tight loop either. `sbatch --wait`,
  `--dependency`, and `--mail-type=END` answer "is it done" without
  querying anything at all — prefer them over any manual check.

## Filesystems

- **Quota errors are cryptic.** The kernel returns generic write
  failures, not "quota exceeded". When `cp`/`tar`/`rsync` fails weirdly,
  check quotas first with `quota` (see `scripts/check_quota.sh`;
  https://docs.rc.fas.harvard.edu/kb/checking-quota-and-usage/.md).
- **`du -sh` over large or deep directory trees can be slow** on any
  FASRC storage tier — prefer `quota <PATH>` for usage checks over a
  full recursive `du`.
- **Don't bulk-tar from a login node.** Bulk file ops hammer the
  metadata server. Move to compute first.
- **netscratch has a 90-day sliding purge.** Migrate files you want to
  keep to a permanent tier. Do **not** `touch` files to reset the purge
  clock after the fact — FASRC policy
  (https://docs.rc.fas.harvard.edu/kb/policy-scratch/.md) treats that as
  filesystem abuse subject to administrative action.
- **`/scratch` is per-node**, wiped between jobs. Don't expect files
  to persist after `salloc` exits.

## Languages and Lmod

### Python

- **`PYTHONPATH` leaks into venvs and conda envs.** Set in `~/.bashrc`,
  it's *prepended* to every Python invocation. Symptom: "I just `pip
  install`ed X but Python imports an old version." Fix:
  ```bash
  echo $PYTHONPATH               # is it set?
  unset PYTHONPATH               # before activating env
  ```
- **Module conflicts.** `module load` doesn't always cleanly replace.
  When in doubt: `module purge; module load ...`.
- **`module load python/...` and `conda activate` interfere.** Pick
  one. Mixing them can pull surprising libs into your `LD_LIBRARY_PATH`.
- **`uv` and `pip` can both write to the same venv** — but only via
  one tool at a time. Don't `pip install` then `uv pip install` in the
  same session expecting consistency.
- **GPU JAX/PyTorch wheels** bundle CUDA 12 — no Lmod CUDA module
  needed. If you `module load cudnn/...` *and* install GPU JAX, the
  duplicate cuDNN can cause runtime conflicts. Pick one.

### R

- **Never size R parallelism with `parallel::detectCores()`.** Per FASRC,
  "it detects the number of physical CPU cores on the compute node, not
  the number allocated to your job" — so it oversubscribes the node and
  hurts neighboring jobs, exactly the failure mode described in
  [`performance.md`](performance.md) for thread-count variables. Use
  `parallelly::availableCores()` (from the `parallelly` package), which
  returns the CPUs allocated to the job. See
  https://docs.rc.fas.harvard.edu/kb/r-parallel/.md.
- **RStudio Server on OOD can't see Lmod or Slurm.** It runs in a
  Bioconductor/rocker container, so `module load` and
  `salloc`/`sbatch`/`srun` aren't available from inside it. Fine for
  single-node multi-core work; use RStudio Desktop (or plain `Rscript`
  under `sbatch`) for anything multi-node. See
  https://docs.rc.fas.harvard.edu/kb/r-packages/.md.

### Stata

- **Stata writes temp files to `/tmp` by default**, so a job whose
  datasets exceed `/tmp` dies with "I/O error writing .dta file" — which
  reads like data corruption but is just a full filesystem. Repoint it at
  node-local scratch before launching:
  ```bash
  export STATATMP=/scratch/$USER/stata_dir
  mkdir -p $STATATMP
  ```
  `/scratch` is per-node and wiped between jobs (see above), which is
  what you want for temp files, and FASRC notes it outperforms a lab
  share here. See https://docs.rc.fas.harvard.edu/kb/stata-on-cluster/.md.

## Git / GitHub

- **Don't bypass safety hooks.** `git commit --no-verify`, `pip install
  --break-system-packages`, etc., are not solutions — they suppress
  symptoms. Diagnose the underlying issue.
- **Force-push, history rewrite, hard reset** require explicit user
  authorization. Pause and confirm before any of these.
- **Pre-commit hooks may run slow on shared/networked storage tiers**
  (lots of small file reads). Either move the repo to `~/` or
  selectively skip slow hooks with rationale.
- **`gh auth login` opens a browser.** On a headless cluster session
  (or from inside a Claude Code session), don't read a raw token from
  an unprotected dotfile like `~/.gh-token` — see
  `references/claude-code-github-pat-setup.md` for the supported
  pattern (`~/.gh-pat-store/local.env`, `chmod 700`/`600`, value
  extracted inline per-command, never a bare `export`/`env`/`printenv`/`set`).
- **FASSE doesn't allow SSH to GitHub at all** — use HTTPS with a PAT
  there instead, and set the FASSE proxy if external repos aren't
  reachable. See `references/git-on-cannon.md`. Don't set that proxy
  on Cannon — it breaks Cannon's internet access.
- **Claude Code's own sandbox blocks `~/.ssh`**, so SSH-based git push
  from inside a Claude Code session on Cannon often doesn't work
  either, even after approving a sandbox-bypass prompt. See
  `references/git-on-cannon.md`'s sandbox-gotcha section.

## Permissions and groups

- **Many homedirs are mode 700.** Diagnostic scans across `/n/home??/`
  must distinguish "absent" from "unreadable". See
  `scripts/tally_claude_users.sh` for the right pattern.
- **Lab fs ACLs.** Group-readable doesn't always mean world-readable
  — a user having one lab as their primary group and another as a
  secondary group (e.g. via a joint appointment or collaboration) is a
  common pattern. Check `id <user>` to confirm before assuming access.
- **Different FASRC storage tiers can propagate ACLs slightly
  differently.** If a file "should" be readable but isn't, try
  recursive `chmod` rather than puzzling over the bits.

## A constrained environment is not a broken one

Claude Code sessions run inside a sandbox that deliberately restricts
parts of the filesystem. When something is unreadable or unwritable,
**that is usually the sandbox boundary, not a cluster fault** — so don't
retry with variations, don't hunt for an alternative path, and don't
escalate it to the user as an outage.

- **A read-only `$HOME` inside a session is the sandbox, not the node.**
  The session's mount namespace remounts the whole `/n/home*` tree `ro`
  while leaving the project directory `rw`. The node itself is fine: the
  same home is writable from the user's own shell on the same host, at
  the same moment.
- **You cannot diagnose this from inside.** `mount`, `findmnt`, and
  `/proc/mounts` all report the *namespace's* view, so they will
  faithfully tell you `/n/home10` is `ro` and give you no way to tell
  sandbox from node. Don't cite them as proof of a cluster problem, and
  don't go check the FASRC status page expecting an incident.
- **Neither sandbox escape hatch helps.** Re-running the command with the
  sandbox disabled doesn't change it, and toggling `/sandbox`
  mid-session doesn't either — the namespace is built at session start,
  so its ID is identical before and after. A write failing *with* the
  sandbox disabled is therefore not evidence of a real filesystem
  problem.
- **The workaround is to hand the command to the user**, prefixed with
  `!`, so it runs in their own shell outside the namespace. That is the
  route for anything that has to land in `~/.claude`.
- **Conversely, don't assume a reported failure means nothing happened.**
  NFS lock-manager flakiness can report "Read-only file system" for a
  write that actually succeeded. Verify with a fresh read before either
  claiming success or retrying.

Some paths inside the repo are bind-mounted to `/dev/null` by the
sandbox (`.env*`, `.git/config`, shell rc files). Those show up as
stray untracked entries in `git status` and as mysterious "Device or
resource busy" on `rm`. They aren't real files and need no cleanup.
