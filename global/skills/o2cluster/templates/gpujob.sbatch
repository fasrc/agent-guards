#!/bin/bash
# O2 GPU Slurm job template — copy and edit.
# Values below are minimum illustrative starting points, not partition
# maximums. Check O2's docs (via llms.txt) for current GPU types and the
# exact --gres syntax before requesting a specific GPU model.
#
#SBATCH -J jobname                 # change me
#SBATCH -p gpu                     # gpu / gpu_quad; gpu_requeue only if the job tolerates preemption
#SBATCH --gres=gpu:1               # only request GPUs the code actually uses
#SBATCH -c 4
#SBATCH --mem=16G
#SBATCH -t 0-02:00                 # D-HH:MM — always set a time limit
#SBATCH -o logs/%x-%j.out          # mkdir -p logs before submitting
#SBATCH -e logs/%x-%j.err
#SBATCH --open-mode=append         # safe if the job is requeued
#SBATCH --mail-type=END,FAIL

set -euo pipefail

# module load <cuda or framework module>   # check `module spider`

export OMP_NUM_THREADS=${SLURM_CPUS_PER_TASK:-1}
export HF_HOME=/n/scratch/users/${USER:0:1}/$USER/cache/huggingface

nvidia-smi
srun python train.py
