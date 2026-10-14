# Partition selection on Cannon

Check the current project's `CLAUDE.md` first — it may set a default
partition for that project's jobs (see its "Follows global guidance"
section), which takes precedence over everything below. Otherwise, run
`spart` to see which partitions you have access to. The user may have
privileged access (a lab-specific or PI-specific queue) — that should
always be tried next. Public partitions below are for the fall-through
case.

This table is a quick-decision aid and can go stale (hardware/limits
change) — for exact, current time/mem/GPU limits, check the official
tables: Cannon
(https://docs.rc.fas.harvard.edu/kb/running-jobs/.md#Slurm_Partitions),
FASSE (https://docs.rc.fas.harvard.edu/kb/fasse/.md#SLURM_and_Partitions
— if the account has FASSE access). FASSE's partition set and limits
differ from Cannon's; don't assume this Cannon-only table applies
there.

## Public partitions you can almost always use

| Partition         | Hardware                       | Time | Mem/node | Use when |
|---|---|---|---|---|
| `sapphire`        | 112c Sapphire Rapids           | 3 d  | 990 GB   | Big CPU jobs, MPI, large-mem |
| `shared`          | 48c Cascade Lake               | 3 d  | 172 GB   | Small/moderate CPU jobs |
| `gpu`             | 64c Ice Lake + 4×A100          | 3 d  | 990 GB   | General GPU work; can be crowded |
| `gpu_h200`        | 112c + 4×H200                  | 3 d  | 990 GB   | Newer GPU, larger memory |
| `gpu_test`        | Ice Lake + A100 MIG slices     | 12 h | 487 GB   | GPU debug; max 2 concurrent jobs |
| `test`            | Sapphire Rapids                | 12 h | 990 GB   | CPU debug, interactive `salloc` |
| `serial_requeue`  | mixed                          | 3 d  | varies   | **Default if `-p` omitted; can be requeued mid-run** |
| `gpu_requeue`     | mixed GPU                      | 3 d  | varies   | Requeue-tolerant GPU work |
| `intermediate`    | —                              | 14 d | —        | Long-running CPU |
| `bigmem`          | —                              | 3 d  | very large | When you blow past 990 GB |
| `bigmem_intermediate` | —                          | 14 d | very large | Long-running and big mem |
| `unrestricted`    | —                              | 365 d | —       | Special permission needed |

## Decision tree

1. **Need a GPU?**
   - Yes, debug → `gpu_test`
   - Yes, production, fits in A100 40 GB → `gpu`
   - Yes, needs H200's 144 GB → `gpu_h200`
   - Yes, can tolerate requeue → `gpu_requeue` (often shorter queues)
2. **Need >12 hours and CPU only?**
   - >3 days → `intermediate`
   - ≤3 days, MPI/big mem → `sapphire`
   - ≤3 days, modest job → `shared`
3. **Just debugging / interactive / under 12 hours?**
   - `test` (CPU) or `gpu_test` (GPU)
4. **Bulk parameter sweep tolerant of restarts?**
   - `serial_requeue` or `gpu_requeue` — often the lowest-queue option,
     just write idempotent code and `--open-mode=append`.

## GPU request flag patterns

```bash
--gpus=1                                  # any GPU
--gpus=4                                  # all 4 on a typical GPU node
--gpus=nvidia_a100-sxm4-80gb:1            # specifically A100 80 GB
--gpus=nvidia_h100:1                      # specifically H100/H200
--constraint="a100"                       # alternative way to constrain
-p gpu_test --gpus=2                      # MIG slices, ~3g.20GB each
```

These demonstrate flag syntax, not a sizing recommendation — as with
the `sbatch` templates, start from the minimum GPU count the workflow
actually needs (including `--gpus=4`, a full node's worth), not a
partition's maximum.

## Etiquette

- Fairshare on Cannon is *lab-scoped*. Burning hours on `serial_requeue`
  affects everyone in the user's group. If a planned job will eat
  >100k core-hours, mention this explicitly.
- The `*_requeue` queues are a kindness — they let your jobs run on
  otherwise-idle hardware that owners might reclaim. Use them when
  you can.
- Don't camp on `salloc` interactively for hours doing nothing — the
  allocation is locked and other people are waiting. Use OOD for
  long sessions, or `sbatch` for unattended work.
