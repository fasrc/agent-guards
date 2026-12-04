# Account facts for `~/.claude/account.md`

> Template for `~/.claude/account.md`. This file (not `~/.claude/CLAUDE.md`)
> is where per-account facts get resolved once and recorded, so later
> sessions read concrete values instead of re-running discovery commands
> every time. It's imported automatically into every session via the
> `@~/.claude/account.md` line near the top of `~/.claude/CLAUDE.md`. The
> bullets below are the source of truth for *what* to record, including
> any account/lab-specific judgment call written into them (e.g.
> whether to prefer a privileged partition, which paid storage tier a
> lab has) — the *how* (discovery commands, the `<your_lab>`
> substitution mechanic in `~/.claude/settings.local.json`, and when to
> re-run a stale fact) lives in the `account-setup` skill; invoke it
> whenever this file is missing or any bullet below still reads as a
> "run `...`" placeholder. Never copy resolved values from this file
> back into `agent-guards`' `global/CLAUDE.md` template — that file must
> stay identical for every unprivileged user.

## Identity
- **User**: run `whoami` (and `id -u` for the uid) — record the result
  here.
- **Groups**: run `groups` (or `id -Gn $USER`) to list primary and
  secondary group memberships — record the primary lab group and any
  other groups relevant to storage paths or partition access here.

## Managed tier
- **Managed tier present**: `yes` if `/etc/claude-code/CLAUDE.md` exists
  on the nodes this account uses, otherwise `no`. Check with
  `ls /etc/claude-code/CLAUDE.md`. This matters because
  `~/.claude/CLAUDE.md` deliberately carries **no** O2 cluster policy
  — it assumes the managed tier supplies it. If this reads `no`, policy
  is simply absent from the session, and `~/.claude/CLAUDE.md` instructs
  Claude to say so before doing cluster work. Re-check after any HMS RC
  announcement about agent configuration, and whenever working from a
  node class this account hasn't used before.

## Defaults
- **Default partition**: run
  `sacctmgr -n show assoc user=$USER format=account,partition,qos%30` to
  see the Slurm account(s) and partitions this account can use, including whether a privileged/lab-owned partition is among
  them. If one exists, ask the lab/PI whether it's the intended default
  for routine jobs — a privileged partition generally means less queue
  contention and newer hardware, but some labs reserve it for priority
  work instead, so don't assume the preference. Record the chosen
  default (plus `interactive` for debug, `gpu` for GPU) here, noting
  explicitly whether it's a privileged partition and whether this
  account prefers it for routine jobs; if no privileged partition
  exists, say so rather than leaving this blank.
- **Storage defaults**: using the primary lab group above, record this
  account's default paths — typically `/n/groups/<lab_group>/` (or
  `/n/data1`/`/n/data2`) for permanent outputs worth keeping, and
  `/n/scratch/users/<first letter>/$USER/` for disposable scratch (purged —
  the no-`touch`-to-dodge-it rule is managed-tier policy). Confirm both
  paths exist and are writable (`quota-v2`) before recording them. If the
  lab has no group storage, say so rather than leaving this blank — the
  skill's fallback (ask the PI, default to scratch) only applies when this
  is genuinely unresolved.
- **Python/environment-manager preference**: record whether this
  account or lab defaults to conda/mamba or `uv`/venv, if there's a
  standing preference (leave blank to have Claude ask each time) — see
  O2's docs (via llms.txt) for the tradeoffs.

## Private/dedicated nodes
> Resolve only when this account actually works from a lab-owned login
> or analysis host that isn't a shared O2 `login*` node or a Slurm
> compute node (confirm the posture with the user directly — don't
> infer one from the hostname). Add one bullet per host once resolved;
> leave this section as-is otherwise.
- *(none resolved yet — e.g. `<hostname>` — apply login-node rules: no
  sustained/multi-core work, no bulk rsync/tar, scheduled tasks on the O2
  cron server, not crontab; confirmed with user on <date>.)*
