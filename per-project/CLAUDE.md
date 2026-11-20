# CLAUDE.md

> Template for a per-project `CLAUDE.md` at a real project's repo root on
> Cannon (not `$HOME` — an ad hoc working directory needs none of this).
> Fill in each section; delete ones that genuinely don't apply.

## Overview
Language(s)/framework(s), what the project does, how it's built/tested/run
(laptop vs. Cannon if they differ). Note build/lint/test tooling (`pytest`,
`make`, `cmake`, CI config) so an agent doesn't rediscover it from scratch.

## Follows global guidance
This project follows `~/.claude/CLAUDE.md` (cluster policy, security rules,
approval gates), `~/.claude/account.md` (group/partition/storage
conventions), and the `cannoncluster` skill (partitions, filesystems, Slurm
mechanics). Don't contradict them here — if this project genuinely needs to
differ (different default partition, non-default storage tier), state the
exception below rather than letting it drift silently. A *stricter* local
rule (e.g. "always go through `bin/` wrapper scripts, never hand-rolled
`rsync`/`sbatch`") isn't a contradiction and needs no exception-statement.

- **Account/group**: from `account.md`'s "Identity" section.
- **Python/other envs**: from global `CLAUDE.md`'s "Environments and shell
  hygiene", unless this project mandates something else (`environment.yml`,
  `pyproject.toml`, container) — state that here if so.
- **Outputs/derived data**: typically a project subdir of the global default
  (`/n/holylabs/<lab_group>/<project>/` or
  `/n/netscratch/<lab_group>/<project>/`), not `$HOME`.
- **Partition/resources for this project's jobs**: default partition, and
  project-specific needs (GPU type, memory-heavy steps, array jobs) — sized
  from the official partition tables, not guessed.
- **Quotas**: `quota <PATH>` before large writes.
- **AI/ML workflows**: follow https://docs.rc.fas.harvard.edu/kb/fasrc-ai-facilitation/
  if applicable.

## Environment
- Job scheduler: SLURM if used — which scripts are `sbatch` vs. `salloc`,
  where job scripts live (`jobs/`, `slurm/`).
- Modules/dependencies: `module load` lines relied on, and/or environment
  manager + lockfile.
- Containers: Singularity/Apptainer `.sif`/`.def` files built or depended on.
- Cluster-specific config dirs (e.g. `.fasrcood/`) that are infra, not
  project content.

## Key scripts / entry points
One bullet each: `<path>` — what it does, how to invoke (CLI args, required
env vars, partition/resources), gotchas. Keep in sync as scripts change.

## Data
One bullet each dataset: location, format, provenance, size (flag anything
needing a non-home tier). Flag sensitive/Level-3 data explicitly — it must
stay on FASSE and never enter a Cannon-hosted repo.

## Containers
One bullet each: base image, what's installed, size, invocation (wrapper
script, `sbatch` template).

## Working in this repository
- Version-control conventions beyond the global git guidance (branch
  naming, commit style, required checks).
- Large binaries/generated artifacts in the repo — flag so agents avoid
  reading/copying them into context.
- `slurm-*.out`/`.err` or other job logs generated into the repo, if any —
  note where, check the matching script before assuming relevance.
