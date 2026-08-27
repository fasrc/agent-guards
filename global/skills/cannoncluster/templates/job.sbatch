#!/bin/bash
# Cannon SLURM job template — copy and edit. The flags below are
# the minimum that prevents silent failures (default mem=100MB,
# no default runtime). Read the comments before submitting.

#SBATCH -J jobname                        # change me
#SBATCH -p PARTITION                      # see references/partitions.md
#SBATCH -c 16                             # cores
#SBATCH --mem=64G                         # MANDATORY (default is 100 MB!)
#SBATCH --gpus=1                          # delete this line for CPU-only
#SBATCH -t 1-00:00:00                     # MANDATORY: D-HH:MM:SS, no default
#SBATCH -o logs/slurm-%j.out
#SBATCH -e logs/slurm-%j.err
#SBATCH --open-mode=append                # safe under requeue partitions
#SBATCH --mail-type=END,FAIL              # remove if you'd rather not get email
##SBATCH --array=1-30                     # uncomment for array jobs;
                                          # index with $SLURM_ARRAY_TASK_ID

# --- Environment ----------------------------------------------------
# Pick ONE of these patterns; don't mix module-loaded Python with conda.

# (a) Lmod Python
module load python/3.10.9-fasrc01

# (b) uv venv
# source ~/.venvs/<project>/bin/activate

# (c) conda env
# source ~/.bashrc
# conda activate <project>

# Audit PYTHONPATH leaks before running:
# unset PYTHONPATH

export OMP_NUM_THREADS=$SLURM_CPUS_PER_TASK

# --- The work -------------------------------------------------------
mkdir -p logs
python myscript.py "$@"

# --- Notes ----------------------------------------------------------
# - Outputs >GB → write to /n/netscratch/<group>/, not the lab Lustre.
# - For requeue partitions: write idempotent code (resume from
#   checkpoint, skip already-done work, etc.) and use --open-mode=append.
# - For long jobs that should survive SSH disconnect during interactive
#   debugging, use `setsid nohup ... &` instead of sbatch.
