# Account facts for `~/.claude/account.md`

> Template for `~/.claude/account.md`. This file (not `~/.claude/CLAUDE.md`)
> is where per-account facts get resolved once and recorded, so later
> sessions read concrete values instead of re-running discovery commands
> every time. It's imported automatically into every session via the
> `@~/.claude/account.md` line near the top of `~/.claude/CLAUDE.md`. The
> first time Claude Code runs against this file in a fresh environment,
> it should run the discovery commands below, fill their results
> directly into the relevant bullets, and remove the "run `...`"
> instructions. It should also substitute the resolved primary lab group
> (below) for any literal `<your_lab>` placeholder found in
> `~/.claude/settings.local.json` (template at `global/settings.local.json`
> in this repo) — substitute only that placeholder text; never add,
> remove, or otherwise change other permission entries in that file as
> part of this pass. The `<your_lab>` substitution isn't strictly a
> first-run step either: any later session that still finds the literal
> placeholder in `~/.claude/settings.local.json` should do the
> substitution then. It's a find-and-replace on an already-established
> fact, not a chance to grant new permissions. Re-run the relevant
> command and update a bullet
> whenever that fact actually changes (new lab, new group, new default
> partition — re-run the `settings.local.json` substitution too if the
> lab group changes) — don't let it go stale. Never copy resolved values from this file
> back into `agent-guards`' `global/CLAUDE.md` template — that file must
> stay identical for every unprivileged user.

## Identity
- **User**: run `whoami` (and `id -u` for the uid) — record the result
  here.
- **Groups**: run `groups` (or `id -Gn $USER`) to list primary and
  secondary group memberships — record the primary lab group and any
  other groups relevant to storage paths or partition access here.

## FASSE access
- **FASSE access**: `yes` if the groups above include `fasse_users`
  and/or `vpn_fasse`, otherwise `no`. `~/.claude/CLAUDE.md`'s "Account
  posture" section reads this field instead of re-running
  `id -Gn $USER` every session — keep it accurate; update it (and
  re-check `id -Gn $USER`) if this account's group memberships change.

## Defaults
- **Default partition**: run `spart` to see partitions this account can
  use, including whether a privileged/lab-owned partition is among
  them. If one exists, ask the lab/PI whether it's the intended default
  for routine jobs — a privileged partition generally means less queue
  contention and newer hardware, but some labs reserve it for priority
  work instead, so don't assume the preference. Record the chosen
  default (plus `test` for debug, `gpu`/`gpu_h200` for GPU) here, noting
  explicitly whether it's a privileged partition and whether this
  account prefers it for routine jobs; if no privileged partition
  exists, say so rather than leaving this blank.
- **Storage defaults**: using the primary lab group above, record this
  account's default paths — typically `/n/holylabs/<lab_group>/` for
  permanent outputs worth keeping, and `/n/netscratch/<lab_group>/` for
  disposable scratch (90-day purge — see `~/.claude/CLAUDE.md`'s "How to
  work on Cannon" section). Confirm both paths exist and are writable
  (`quota <PATH>`) before recording them. Also ask the lab/PI whether a
  paid storage tier has been purchased (Compute Storage, Lab Storage,
  Long-term Storage, Tape, or FASSE — see the `cannoncluster` skill's
  `references/filesystems.md` tier table for what each is for); if so,
  record its name and path here too, confirmed via `quota -g <group>
  <path>`. If not purchased, say so rather than leaving this blank — the
  skill's fallback (ask the PI, default to netscratch) only applies when
  this is genuinely unresolved. **On FASSE**, these Cannon paths don't
  apply — see
  https://docs.rc.fas.harvard.edu/kb/fasse/.md#Your_lab_directory for
  FASSE's own lab directory conventions (if FASSE access above is
  `yes`).
- **Python/environment-manager preference**: record whether this
  account or lab defaults to conda/mamba or `uv`/venv, if there's a
  standing preference (leave blank to have Claude ask each time) — see
  the `cannoncluster` skill for the tradeoffs.

## Private/dedicated nodes
> Resolve only when this account actually works from a lab-owned login
> or analysis host that isn't a shared Cannon `*login*` node or a Slurm
> compute node (confirm the posture with the user directly — don't
> infer one from the hostname). Add one bullet per host once resolved;
> leave this section as-is otherwise.
- *(none resolved yet — e.g. `holybioinf.rc.fas.harvard.edu` — apply
  login-node rules: no sustained/multi-core work, no bulk rsync/tar,
  use `scrontab` not crontab; confirmed with user on <date>.)*
