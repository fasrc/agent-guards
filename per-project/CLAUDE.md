# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

> Template for a per-project `CLAUDE.md`, meant to live at the root of
> a real software project's repository on FAS RC Cannon (not in
> `$HOME` — that's a different, simpler case: an ad hoc personal
> working directory with no build/lint/test tooling, which doesn't
> need most of the sections below). Fill in each section for the
> actual project; delete sections that genuinely don't apply rather
> than leaving them blank.

## Overview

Describe what this project is (language(s), framework(s), what it does), and how it's typically built/tested/run — on a laptop as well as on Cannon, if those differ. Note the build, lint, and test tooling (e.g. `pytest`, `make`, `cmake`, a specific CI config) so an agent doesn't have to rediscover it from scratch.

## Follows global guidance

This project follows the global `~/.claude/CLAUDE.md` — the source of truth for cluster policy, security rules, and approval gates — and `~/.claude/account.md`, the source of truth for this account's group/partition/storage conventions — plus the `cannoncluster` skill (`~/.claude/skills/cannoncluster/`), which is the source of truth for partitions, filesystems, and SLURM mechanics. Do not contradict any of these here; if this project genuinely needs to differ (e.g. a different default partition for its jobs, a non-default storage tier for its outputs), state the exception explicitly below rather than letting it silently drift. A rule here that's *stricter* than the global file or skill (e.g. "always go through wrapper scripts in `bin/`, never hand-rolled `rsync`/`sbatch`") is not a contradiction — only state an exception when this project needs to do something the global file or skill actively forbids, or is forbidden from something they require.

- **Account/group**: from the account's `~/.claude/account.md`'s "Identity" section.
- **Python/other envs**: from the global `CLAUDE.md`'s "Environments and shell hygiene" section (which routes to FASRC's per-language setup docs via the `cannoncluster` skill), unless this project mandates something different (e.g. a project-specific `environment.yml`, `pyproject.toml`, or container) — state that here if so.
- **Outputs / derived data for this project**: where this project's build artifacts, logs, and generated data should live — typically under a project-specific subdirectory of the global default (`/n/holylabs/<lab_group>/<project>/` or `/n/netscratch/<lab_group>/<project>/`), not `$HOME`.
- **Partition and resource limits for this project's jobs**: default partition to use for this project's SLURM jobs, and any project-specific resource needs (GPU type, memory-heavy steps, array jobs). Set `-t`/`--mem`/etc. per the official Cannon/FASSE partition tables referenced in the global `CLAUDE.md`, not by guessing.
- **Quotas**: check with `quota <PATH>` before large writes.
- **AI/ML workflows**: follow the FASRC AI docs — https://docs.rc.fas.harvard.edu/kb/fasrc-ai-facilitation/ — if this project involves any.

## Environment

- Job scheduler: SLURM, if this project runs jobs. Note which scripts are `sbatch` vs `salloc`-driven, and where SLURM job scripts live in the repo (e.g. `jobs/`, `slurm/`).
- Modules/dependencies: `module load ...` lines this project relies on, and/or the environment manager (conda/mamba/uv/venv) and lockfile it uses.
- Containers, if used: Singularity/Apptainer `.sif` images or `.def` files this project builds or depends on, and where they live.
- Any cluster-specific config directories (e.g. `.fasrcood/` for Open OnDemand) that are infrastructure, not project content.

## Key scripts / entry points

List the actual entry points here, one bullet each: `<path>` — what it does, how to invoke it (CLI args, required env vars, partition/resources it needs), and any gotchas. Keep this in sync as scripts are added/removed/changed — it's the fastest way for an agent to avoid re-deriving behavior from scratch every session.

## Data

List datasets this project reads/writes, one bullet each: location, format, provenance, and size (flag anything large enough to need a non-home storage tier). Flag anything containing sensitive or Level 3 data explicitly — see the global `CLAUDE.md` FASSE note; Level 3 data must stay on FASSE and never enter this repo if the repo lives on Cannon.

## Containers

List container definitions/images this project uses, one bullet each: base image, what's installed, size (if large), and how to invoke them (wrapper script, `sbatch` template, etc.).

## Working in this repository

- Version control conventions specific to this project (branch naming, commit style, required checks) beyond whatever's in the global `CLAUDE.md`/skill's git guidance.
- Any large binaries or generated artifacts that live in the repo directly (or shouldn't, but sometimes do) — flag these so agents avoid reading or copying them into context.
- `slurm-*.out`/`.err` or other job logs, if the project generates them into the repo — note where, and check the matching script before assuming relevance.
