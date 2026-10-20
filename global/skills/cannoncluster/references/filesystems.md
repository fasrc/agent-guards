# Filesystems on Cannon

This page covers Cannon (Level 2) storage only. If the account also
has FASSE access (`id -Gn $USER` includes `fasse_users`/`vpn_fasse`)
and a session is running on a FASSE node, FASSE has its own separate
storage tiers and policies — see https://docs.rc.fas.harvard.edu/kb/fasse/.md,
and specifically
https://docs.rc.fas.harvard.edu/kb/fasse/.md#Your_lab_directory for where
a FASSE lab's data actually lives (none of the Cannon paths in the
tier table below apply there) — and Level 3 data must never move
between FASSE and Cannon.

Cannon has multiple storage tiers with very different policies on
backup, retention, and quota. The wrong choice causes either lost
work (purged scratch) or group-wide quota lockouts (a full storage
tier). Source for the tier definitions below:
https://docs.rc.fas.harvard.edu/kb/data-storage-workflow-rdm/.md.

## Storage Modernization Initiative (in progress)

FASRC is retiring several legacy paid-tier storage backends (Lustre-based
`holylfs05`/`holylfs06`, `holystore01`, `bos-isilon`/`holy-isilon`,
`boslfs02`, and NFS mounts `b-nfs-01`/`b-nfs-10`, `h-nfs15`/`h-nfs-20`)
and consolidating them into two newly-named offerings: **Compute
Storage** (`/n/compute_storage/pi_lab`) and **Lab Storage**
(`/n/lab_storage/pi_lab`). The paid-tier table below already uses this
current naming and these paths — no update needed there.

**netscratch, `/n/holylabs` (Lab Directory), and home folders are
explicitly unaffected by this migration and remain in their current
locations.** Don't assume those paths need updating, and don't warn
users about migration impact to them.

Status/schedule: https://www.rc.fas.harvard.edu/data-storage/. FAQ
(path-format guidance, e.g. use `/n/lab_storage/pi_lab`, grep scripts
for hardcoded legacy paths like `isilon`):
https://docs.rc.fas.harvard.edu/kb/storage-modernization-initiative-faqs/.md.

## Tier summary

**Complimentary (every account/lab has these by default):**

| Path                              | Quota tier                    | Backup            | Retention           | What it's for |
|---|---|---|---|---|
| `~/` (Home Directory, `/n/home??/<user>`) | 100 GiB fixed        | Daily+weekly snapshots + DR | Permanent | Code, dotfiles, venvs, small notebooks |
| `/n/holylabs/<lab>/` (Lab Directory) | 4 TiB fixed          | None              | Permanent           | Curated reference data; small permanent group tier |
| **`/n/netscratch/<lab>/`**        | **50 TiB fixed**              | None              | **90-day sliding purge** | **Default for new derived data.** |
| `/scratch` (per-node)             | per-node, fast SSD            | None              | Wiped between jobs  | Per-job temp, SSD speed |
| `$TMPDIR`                         | small                         | None              | Per-job             | Tiny temp, auto-cleaned |

**Paid (only if the lab has purchased one — check with your PI):**

| Name | Mount | What it's for |
|---|---|---|
| Compute Storage | `/n/compute_storage/pi_lab` | High-performance, AI/ML-optimized active workflows |
| Lab Storage | `/n/lab_storage/pi_lab` | General-purpose raw/project data, larger than the free 4 TiB Lab Directory |
| Long-term Storage | `/n/long_term/pi_lab` | Archival retention for institutional/compliance requirements |
| Tape (NESE) | via Globus transfer | Inactive data after project completion |
| FASSE | `/n/fasse/pi_lab_projectname_l3` | Sensitive/DUA/IRB data, up to Security Level 3 |

Some labs have purchased one of these paid tiers — check with your PI,
and confirm via `quota -g <group> <path>`.

## How to choose

**Check the account's `~/.claude/account.md` and this project's
`CLAUDE.md` first** — `account.md`'s "Storage defaults" field records
this lab's resolved default output path and whether it has purchased a
paid tier (not a universal fact — some accounts' `account.md` defaults
derived-data outputs straight to a permanent `/n/holylabs/<lab>/<project>/`
tier instead and treats netscratch as scratch-only, or records a paid
Lab/Long-term Storage allocation this lab has); a project's own
`CLAUDE.md` "Outputs / derived data for this project" section is the
more specific override when both exist.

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
| Final published artifacts / long-term retention                            | The lab's paid Lab Storage or Long-term Storage tier, if purchased (`/n/lab_storage/pi_lab/<project>/` or `/n/long_term/pi_lab/<project>/`); otherwise `/n/holylabs/<lab>/<project>/` if it fits the 4 TiB free allocation |

## Keeping data past the netscratch purge

`/n/netscratch/<group>/` is the right default for project work, but
files idle for 90 days get purged. **Do not `touch` files to reset
their timestamps and dodge the purge** — FASRC's scratch policy
(https://docs.rc.fas.harvard.edu/kb/policy-scratch/.md) explicitly
permits setting timestamps *when data first lands* in scratch, but
says resetting them *afterward* to avoid deletion "is an abuse of the
filesystem and will result in administrative action."

If something needs to survive past 90 days, **move it** to a
permanent tier instead:

```bash
rsync -aHv /n/netscratch/<group>/<project>/ /n/holylabs/<lab>/<project>/
# or, for larger/final data (if the lab has a paid Lab/Long-term Storage allocation):
rsync -aHv /n/netscratch/<group>/<project>/ /n/lab_storage/pi_lab/<project>/
```

Check the destination's quota first (see below).

## Quota checking (always before a >GB write)

FASRC's documented tool is the `quota` wrapper
(https://docs.rc.fas.harvard.edu/kb/checking-quota-and-usage/.md), which
covers home, `/n/holylabs`, `/n/netscratch`, and any paid tier a lab
has purchased — it's the one interface to use for every tier.

```bash
# Home + every group's holylabs/netscratch quota
~/.claude/skills/cannoncluster/scripts/check_quota.sh

# Also check group quota on an additional (e.g. paid) tier
~/.claude/skills/cannoncluster/scripts/check_quota.sh /n/lab_storage/pi_lab

# One group, one filesystem, directly
quota -g <group> /n/lab_storage/pi_lab
# or, for verbose detail:
quota -v /n/lab_storage/pi_lab          # shows the underlying quota mechanism
```

When you see a group >90% full on any tier:
- Default any new outputs to `/n/netscratch/<group>/`
- Flag the cost of any plan that writes >10 GB persistently to the
  full tier.
- For migrations, `rsync -aHv` is the safe choice; check the
  destination quota first.

## Large-filesystem gotchas

- **`du -sh` is slow over huge/deep directory trees** on any FASRC
  tier — full `du -sh` over millions of files can take hours. Prefer
  `quota <PATH>` for tier-level usage, and reserve `du` for a specific,
  known-small subdirectory.
- **Many small files perform poorly.** If you're writing >1k files per
  directory, consider sharding into subdirs or aggregating into HDF5 /
  Parquet / tar.
- **The login node shares the same storage mounts as compute nodes.**
  Don't do bulk file ops (tar, rsync) on the login node; move to a
  compute node first.
