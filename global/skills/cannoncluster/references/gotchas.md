# Cannon gotchas — extended catalogue

The big ones are in `SKILL.md`. This is the long tail — things that
have bitten real users on Cannon and are worth checking when something
"isn't working."

## Job submission

- **No default runtime.** `-t` is mandatory. Forgetting it produces
  a confusing error. Always `--time=H:MM:SS` or `D-HH:MM:SS`.
- **Default memory is 100 MB.** Always set `--mem` (or `--mem-per-cpu`
  for MPI). The OOM killer ignoring your numpy arrays is the symptom.
- **`-J` matters.** Set a meaningful job name (`-J relxill_grid`) so
  `squeue -u $USER` is readable.
- **Default partition is `serial_requeue`.** Jobs there can be
  preempted and requeued. Use `--open-mode=append` and write
  idempotent code, or pick a non-requeue partition.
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
- **Don't hammer the Slurm controller.** `squeue`/`sinfo`/`scontrol`/
  `lsload`/`showq` at most once per 10 minutes — no polling loops, no
  repeated calls faster than that cadence. "Periodically" above means
  that cadence, not a watch loop. The account's `CLAUDE.md` carries this
  as a hard rule and is authoritative.

## Filesystems

- **Quota errors are cryptic.** The kernel returns generic write
  failures, not "quota exceeded". When `cp`/`tar`/`rsync` fails weirdly,
  check quotas first with `quota` (see `scripts/check_quota.sh`;
  https://docs.rc.fas.harvard.edu/kb/checking-quota-and-usage/).
- **`du -sh` over large or deep directory trees can be slow** on any
  FASRC storage tier — prefer `quota <PATH>` for usage checks over a
  full recursive `du`.
- **Don't bulk-tar from a login node.** Bulk file ops hammer the
  metadata server. Move to compute first.
- **netscratch has a 90-day sliding purge.** Migrate files you want to
  keep to a permanent tier. Do **not** `touch` files to reset the purge
  clock after the fact — FASRC policy
  (https://docs.rc.fas.harvard.edu/kb/policy-scratch/) treats that as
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
  https://docs.rc.fas.harvard.edu/kb/r-parallel/.
- **RStudio Server on OOD can't see Lmod or Slurm.** It runs in a
  Bioconductor/rocker container, so `module load` and
  `salloc`/`sbatch`/`srun` aren't available from inside it. Fine for
  single-node multi-core work; use RStudio Desktop (or plain `Rscript`
  under `sbatch`) for anything multi-node. See
  https://docs.rc.fas.harvard.edu/kb/r-packages/.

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
  share here. See https://docs.rc.fas.harvard.edu/kb/stata-on-cluster/.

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
  pattern (`~/.secrets/local.env`, `chmod 700`/`600`, value extracted
  inline per-command, never a bare `export`/`env`/`printenv`/`set`).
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
