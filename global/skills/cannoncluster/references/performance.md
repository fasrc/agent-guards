# Code, resource, and workflow efficiency on Cannon

Cannon is a shared, competitively-scheduled resource. Sizing a job from a
guess instead of a measurement, leaving threads oversubscribed, or letting
short jobs pile up all cost other users, not just the account running them.
This page covers efficiency practices that sit alongside — not instead of —
the job-submission and filesystem guidance in `SKILL.md`,
[`partitions.md`](partitions.md), and [`gotchas.md`](gotchas.md).

## Resource sizing: measure before you guess

Never size a `-c`/`--mem`/`-t`/`--gpus` request from scratch. Run a small
representative test first, then measure actual utilization:

```bash
jobstats <jobid>        # FASRC's own tool: docs.rc.fas.harvard.edu/kb/jobstats/
```

`jobstats` reports CPU, CPU-memory, GPU, and GPU-memory utilization (plus
automated recommendations) and is explicitly preferred over `seff` on this
cluster, especially for GPU jobs. Add `--mail-type=END` to a job's `sbatch`
script to get the results emailed automatically. It doesn't work for jobs
under 1 minute — fall back to `seff <jobid>` for those. Target roughly 90%+
CPU utilization and 80%+ memory utilization; size the real request from what
you measure, then scale up carefully rather than jumping straight to a
partition's max.

**A killed job's memory usage is censored, not measured.** If the job
you're sizing from was terminated by the OOM killer (check
`sacct -j <jobid> --format=JobID,State,ExitCode,MaxRSS` for
`State=OUT_OF_MEMORY` or a `SIGKILL`/137 exit code, or `jobstats`'s own
report of the kill), its reported `MaxRSS`/memory utilization is the
`--mem` ceiling it hit before being killed — not what it actually
needed. `MaxRSS=31649M` against `--mem=32000M` means "ran out of room
at 31.6 GB," not "needed 31.6 GB." Treating that number as a
measurement and nudging `--mem` up by a plausible-looking margin (32 GB
→ 40 GB) routinely just moves the wall one rung higher and reproduces
the same failure, burning another full queue wait to learn nothing
new. When a job was killed, don't fine-tune from its reported number:
jump `--mem` well past your best guess at the real requirement (e.g.
double it, or move to the next large step the workload could plausibly
need) to get a successful run with headroom, *then* use that
successful run's `jobstats`/`MaxRSS` output — which now reflects actual
peak usage, not a ceiling — to size the final request down.

This is what determines the *right* value for a given workflow — the
"minimum illustrative value" comments already in `SKILL.md`'s `sbatch`
boilerplate and the `templates/*.sbatch` files are a safe starting point,
not a substitute for measuring the actual job.

## Code and workflow optimization order

When asked to speed something up, work in this order — don't skip ahead to
low-level tuning before the earlier steps are settled:

1. Correctness
2. Safety and reproducibility
3. Algorithms and data structures
4. I/O behavior
5. Optimized libraries
6. Parallelism
7. Low-level tuning

Don't introduce parallelism (threads, multiprocessing, MPI, GPU) merely
because multiple CPUs/GPUs are available — verify the code can actually use
them first, and benchmark scaling before requesting a larger allocation.

For Python (or other interpreted-language) work, prefer libraries that push
performance-critical work into optimized native code — NumPy, SciPy,
PyTorch, JAX, Numba, Cython, Polars, or an appropriate domain-specific
library — over large element-by-element interpreted loops.

Don't claim code is "optimized" without measurement: establish a
representative baseline, profile the workload, identify the actual
bottleneck, make a targeted change, then re-measure.

## Thread-count environment variables

`SKILL.md`'s `sbatch` boilerplate already sets `OMP_NUM_THREADS` from the
allocation. Depending on which libraries a workload actually uses, also
check/set:

```text
OPENBLAS_NUM_THREADS
MKL_NUM_THREADS
NUMEXPR_NUM_THREADS
```

Always derive these from the Slurm allocation (`$SLURM_CPUS_PER_TASK` or
equivalent) — never hardcode a thread count. An unset value can let a
library spawn far more threads than the allocation actually has, silently
oversubscribing the node and hurting neighboring jobs, not just your own.

## Aggregate short jobs

Large numbers of very short jobs place excessive load on the scheduler.
When practical, aggregate work so each job performs at least ~10-30 minutes
of useful computation — process several inputs per job, use a `--array` job
with appropriately sized elements, or run multiple sequential tasks inside
one allocation. Never add an artificial `sleep` just to make a job look
longer — the goal is more useful work per job, not more elapsed time.

## Orphaned dev-tool processes

Tools like VS Code Remote, Jupyter kernels, language servers, debug
adapters, and build daemons can keep running on a login or compute node
after a session ends. If `ps -u $USER` turns up processes that look stale
or abandoned — especially ones spawned by an editor/IDE — point them out to
the user and offer to terminate them rather than assuming they're still
wanted. For anything running under Slurm, use `scancel`, not a direct
`kill` on the compute-node process.

## Recurring/periodic tasks: `scrontab`, not cron

Cannon's documented mechanism for recurring batch jobs is `scrontab`
(https://docs.rc.fas.harvard.edu/kb/scrontab/.md), not a traditional
login-node crontab. Entries use standard cron time-format syntax, but
`scrontab` actually submits them through Slurm rather than running them
directly on a login node — relevant since login-node processes are
cgroup-limited to 1 core/8GB and get killed without warning if they exceed
that.

Whenever a session uses, modifies, or recommends `scrontab`, first list the
user's existing entries and ask whether each one is still needed — do this
every session `scrontab` comes up, not just the first time. Never remove,
disable, or modify an existing entry without the user's explicit approval.
