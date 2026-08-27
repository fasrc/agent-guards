# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

This is not a software project — it's a personal home directory on Harvard FASRC's Cannon HPC cluster (SLURM job scheduler). Its contents are ad hoc job scripts, Singularity container definitions/images, and small scratch datasets, not a version-controlled codebase. There is no build, lint, or test tooling.

## Follows global guidance

This directory (and every other project) follows the global `~/.claude/CLAUDE.md` — the source of truth for account/group and conventions — plus the `cannoncluster` skill (`~/.claude/skills/cannoncluster/`), which is the source of truth for partitions, filesystems, and SLURM mechanics. Do not contradict either here; if something genuinely needs to differ, update the global file/skill or note the exception explicitly. Key conventions that apply to work in this directory:

- **Account/group**: `mjoshiunpriv` (uid 65034), primary group `mcfee_lab`. Not in `mjoshi_lab`/`jharvard_lab`.
- **Python envs**: `module load python`, then a *vanilla* mamba env (`mamba create -n <env> python=<ver> pip wheel`; `source activate <env>`; `mamba install`/in-env `pip`). Never base, miniforge, anaconda, or bare pip. Follow https://docs.rc.fas.harvard.edu/kb/python-package-installation/.
- **Outputs / derived data**: default to `/n/holylabs/mcfee_lab/<project>/` (persistent, 4 TiB); use `/n/netscratch/mcfee_lab/` only for disposable scratch (90-day purge).
- **Default partition**: `sapphire` (or `test` for debug, `gpu`/`gpu_h200` for GPU). Always set `-t` and `--mem`.
- **Quotas**: check with `quota <PATH>`.
- **AI/ML workflows**: follow the FASRC AI docs — https://docs.rc.fas.harvard.edu/kb/category/ai/.

## Environment

- Job scheduler: SLURM. Jobs are submitted with `sbatch <script>.sh` or `.job`; interactive nodes are attached with `salloc`.
- Software is loaded via environment modules, e.g. `module load python`, `module load gurobi`.
- Containers are run via Singularity/Apptainer (`.sif` images in `singularity/`).
- `.fasrcood/` is FASRC's Open OnDemand config directory — not user content.

## Key scripts

- `runscript.sh` — SLURM batch script (partition `test`) that loads the `python` and `gurobi` modules; the actual Gurobi invocation lines are commented out, so this currently just prints a confirmation message. `gurobi-test.py` (a curve-fitting LP built with `gurobipy`) is the program it's meant to run.
- `vscode.job` — SLURM batch script that downloads the VS Code CLI into a scratch tempdir and starts `code tunnel` for remote-tunnel access to the compute node. `vscode-job-id` stores the job ID so the node can be re-attached with `srun --jobid $(cat vscode-job-id) --pty /bin/bash`.
- `attachtestunpiv.sh` — SLURM batch script that runs `strace sleep 600` on a `test`-partition node, used for debugging/tracing under the unprivileged account (`straceunpriv.out`/`.err` are its outputs).
- `test_python.py` — standalone preprocessing script; expects `sample_name`, `fov`, and `bit` as positional CLI args and writes logs to `preprocess/logs/{sample_name}_{bit}_fov_{fov}.log` (that directory must exist before running).
- `gurobi-test.py` — example Gurobi optimization model (robust linear curve fitting via LP), written for Gurobi 9.1.0 / Python 3.7.

## Data

- `cluster-analysis/*.csv` — pipe-delimited (`|`) SLURM accounting data (likely from `sacct`), with columns like `AllocCPUS`, `AllocTRES`, `AveCPU`, `AveRSS`, `ConsumedEnergy`, `WorkDir`. Used for analyzing this user's own cluster resource usage.

## Containers

- `singularity/lolcow.def` — Singularity definition file (Ubuntu 22.04 base, installs `cowsay`/`lolcat`) used as a minimal test image; several `.sif` builds of it exist (`lolcow_latest.sif`, `lolcow_from_docker.sif`, `lolcow_thistutorial.sif`).
- `singularity/alphafold_2.3.2.sif` — AlphaFold container image (large, 5GB+); no wrapper script present in this directory for invoking it.
- `singularity/ubuntu_latest.sif` — plain Ubuntu base image.

## Working in this directory

- There's no git repository here — changes aren't tracked by version control. Be cautious with destructive file operations.
- `slurm-*.out` files are job stdout logs from past `sbatch` submissions; check the matching script for what job produced them before assuming relevance.
- Several large binaries live here directly (`.sif` images, `code`, `vscode_cli.tar.gz`) — avoid reading or copying these into context.
