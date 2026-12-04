#!/bin/bash
# O2 CPU Slurm job template — copy and edit.
# -c/--mem/-t below are deliberately small minimum illustrative values,
# never a partition's max. Measure a small test run (sacct / seff) and size
# up from that. Partition limits: O2's docs via llms.txt.
#
#SBATCH -J jobname                 # change me
#SBATCH -p short                   # short ≤12h, medium ≤5d, long ≤30d — shortest that fits
#SBATCH -c 1                       # cores — size to the workload
#SBATCH --mem=2G                   # always set memory explicitly
#SBATCH -t 0-01:00                 # D-HH:MM — always set a time limit
#SBATCH -o logs/%x-%j.out          # mkdir -p logs before submitting
#SBATCH -e logs/%x-%j.err
#SBATCH --mail-type=END,FAIL

set -euo pipefail

# Load modules here (check `module spider <name>` for the exact names/prereqs)
# module load <compiler>/<version> <tool>/<version>

export OMP_NUM_THREADS=${SLURM_CPUS_PER_TASK:-1}

# Package/model caches go to scratch, not /home
export PIP_CACHE_DIR=/n/scratch/users/${USER:0:1}/$USER/cache/pip
export HF_HOME=/n/scratch/users/${USER:0:1}/$USER/cache/huggingface

srun python my_script.py
