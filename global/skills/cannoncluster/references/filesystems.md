# Filesystems on Cannon

This page covers Cannon (Level 2) storage only. If the account also
has FASSE access (`id -Gn $USER` includes `fasse_users`/`vpn_fasse`)
and a session is running on a FASSE node, FASSE has its own separate
storage tiers and policies — see https://docs.rc.fas.harvard.edu/kb/fasse/,
and specifically
https://docs.rc.fas.harvard.edu/kb/fasse/#Your_lab_directory for where
a FASSE lab's data actually lives (none of the Cannon paths in the
tier table below apply there) — and Level 3 data must never move
between FASSE and Cannon.

Cannon has multiple storage tiers with very different policies on
backup, retention, and quota. The wrong choice causes either lost
work (purged scratch) or group-wide quota lockouts (full Lustre).

## Tier summary

| Path                              | Quota tier                    | Backup            | Retention           | What it's for |
|---|---|---|---|---|
| `~/` (home, `/n/home??/<user>`)   | ~100 GiB per user             | Daily snapshots + DR | Permanent        | Code, dotfiles, venvs, small notebooks |
| `/n/holylabs/<lab>/`              | small, e.g., 4 TiB            | None              | Permanent           | Curated reference data; per-group small tier |
| `/n/holylfs06/LABS/<lab>/`        | per-group, often hundreds TB  | None              | Permanent           | Group's main Lustre. **Check quota before write.** |
| **`/n/netscratch/<lab>/`**        | **50 TiB per group**          | None              | **90-day sliding purge** | **Default for new derived data.** |
| `/scratch` (per-node)             | per-node, fast SSD            | None              | Wiped between jobs  | Per-job temp, SSD speed |
| `$TMPDIR`                         | small                         | None              | Per-job             | Tiny temp, auto-cleaned |

Some labs also have additional dedicated tiers (e.g., a per-PI Lustre
allocation) — check via `quota -g <group> <path>`.

## How to choose

**Check the account's `~/.claude/account.md` and this project's
`CLAUDE.md` first** — either may override the netscratch default below
(e.g. some accounts' `account.md` defaults derived-data outputs
straight to a permanent `/n/holylabs/<lab>/<project>/` tier instead and
treats netscratch as scratch-only; a project's own `CLAUDE.md` "Outputs
/ derived data for this project" section is the more specific override
when both exist).

Don't scatter job logs, scratch scripts, or debug output into a
project's working tree by default — route them to `logs/` (as the
`sbatch` templates already do) or a scratch tier, and remove
throwaway files once a task is done. See the account's `CLAUDE.md`
"Workspace Hygiene" section.

| You're producing… | Put it in… |
|---|---|
| New code / dotfiles / a venv      | `~/` |
| New training data / sim outputs / model checkpoints / intermediate Parquet | `/n/netscratch/<group>/<project>/` |
| Curated reference data team uses repeatedly                                 | `/n/holylabs/<lab>/` (after deciding it's worth a permanent slot) |
| Per-job intermediate files (shuffles, tmp Parquet, scratch checkpoints)     | `/scratch/$USER/$SLURM_JOB_ID/` (wiped end-of-job — that's a feature) |
| Final published artifacts                                                   | `/n/holylfs06/LABS/<lab>/<project>/` (after confirming quota) |

## Keeping data past the netscratch purge

`/n/netscratch/<group>/` is the right default for project work, but
files idle for 90 days get purged. **Do not `touch` files to reset
their timestamps and dodge the purge** — FASRC's scratch policy
(https://docs.rc.fas.harvard.edu/kb/policy-scratch/) explicitly
permits setting timestamps *when data first lands* in scratch, but
says resetting them *afterward* to avoid deletion "is an abuse of the
filesystem and will result in administrative action."

If something needs to survive past 90 days, **move it** to a
permanent tier instead:

```bash
rsync -aHv /n/netscratch/<group>/<project>/ /n/holylabs/<lab>/<project>/
# or, for larger/final data:
rsync -aHv /n/netscratch/<group>/<project>/ /n/holylfs06/LABS/<lab>/<project>/
```

Check the destination's quota first (see below).

## Quota checking (always before a >GB write)

FASRC's documented tool is the `quota` wrapper
(https://docs.rc.fas.harvard.edu/kb/checking-quota-and-usage/), which
covers home, `/n/holylabs`, `/n/netscratch`, and Lustre (`/n/holylfs*`)
— prefer it over raw `lfs quota` unless you specifically want Lustre
internals.

```bash
# Home + every group's holylabs/netscratch quota
~/.claude/skills/cannoncluster/scripts/check_quota.sh

# Also check group quota on an additional tier, e.g. Lustre
~/.claude/skills/cannoncluster/scripts/check_quota.sh /n/holylfs06

# One group, one filesystem, directly
quota -g <group> /n/holylfs06
# or, for raw Lustre detail:
quota -v /n/holylfs06          # prints the underlying lfs quota invocation
lfs quota -h -g <group> /n/holylfs06
```

When you see a group >90% full on any tier:
- Default any new outputs to `/n/netscratch/<group>/`
- Flag the cost of any plan that writes >10 GB persistently to the
  full tier.
- For migrations, `rsync -aHv` is the safe choice; check the
  destination quota first.

## Lustre-specific gotchas

- **`du` is slow on Lustre.** Use `lfs find` / `quota` / `df` for
  size queries; full `du -sh` over millions of files takes hours.
- **Many small files perform poorly.** If you're writing >1k files per
  directory, consider sharding into subdirs or aggregating into HDF5 /
  Parquet / tar.
- **Striping**: most users never need to set this, but for very large
  single files (>50 GB) `lfs setstripe -c 8 <path>` before writing
  improves throughput.
- **The login node mounts the same Lustre as compute nodes.** Don't do
  bulk file ops (tar, rsync) on the login node; they're effectively
  CPU-heavy and hammer the metadata server.
