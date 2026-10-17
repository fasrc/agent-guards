#!/bin/bash
# Cannon CPU SLURM job template (sapphire partition) — copy and edit.
# The flags below are the minimum that prevents silent failures
# (default mem=100MB, no default runtime). Read the comments before
# submitting.
#
# -c/--mem/-t below are deliberately small — templates should use
# minimum illustrative values, never a partition's max limits. Scale
# up to what the actual workflow needs; sapphire's per-node maximums
# (112 cores, 990G mem, 3-day walltime) are documented at the links
# below if you need them.
#
#SBATCH -J jobname                        # change me
#SBATCH -p sapphire                       # never default — check this project's
#                                         # CLAUDE.md first, else see references/partitions.md;
#                                         # confirm limits against the official tables:
#                                         # Cannon docs.rc.fas.harvard.edu/kb/running-jobs/#Slurm_Partitions
#                                         # FASSE docs.rc.fas.harvard.edu/kb/fasse/#SLURM_and_Partitions
#SBATCH -c 2                              # cores — minimum illustrative value, size to workflow
#SBATCH --mem=4G                          # MANDATORY (default is 100 MB!) — minimum illustrative value
#SBATCH -t 1:00:00                        # MANDATORY: D-HH:MM:SS, no default — minimum illustrative value;
#                                         # check `sinfo -T` for an upcoming maintenance reservation first,
#                                         # and `scontrol show job <jobid>`'s Reason/StartTime after submitting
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
# - Outputs >GB → write to /n/netscratch/<group>/, not the lab's smaller
#   Lab Directory tier (/n/holylabs).
# - For requeue partitions: write idempotent code (resume from
#   checkpoint, skip already-done work, etc.) and use --open-mode=append.
# - This template *is* the right way to run long jobs — don't fall back
#   to backgrounding under salloc (`nohup`/`setsid`/`&`) to dodge an SSH
#   disconnect; that orphans the process outside SLURM's job accounting.
#   Monitor with `squeue -u $USER`, `tail -f logs/slurm-%j.out`, or
#   `sacct -j <jobid>` after it finishes — and check `scontrol show
#   job <jobid>`'s Reason/StartTime once right after submitting: a job
#   ID in squeue isn't proof it's running (see references/partitions.md).
