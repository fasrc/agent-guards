# FAS RC Cannon/FASSE — account standard for unprivileged accounts

> Fixed standard, identical for every unprivileged FAS RC account, with no
> placeholders and nothing to resolve on first run. Account-specific facts live
> in the imported `~/.claude/account.md`; project-specific exceptions live in
> that project's own `CLAUDE.md`.
>
> **FASRC cluster policy is not in this file.** It is delivered by the managed
> tier at `/etc/claude-code/CLAUDE.md`, which loads before this file in every
> session and cannot be excluded. Do not restate policy here — login-node
> limits, Slurm cadence, job pacing, FASSE separation, scratch purge, AUP/DUA
> obligations, permission semantics, and untrusted-content handling are all
> managed-tier content. This file carries only what the managed tier cannot
> know or should not impose: this account's facts, job mechanics, and personal
> workflow preferences.

This account's resolved identity, FASSE status, and defaults are imported
automatically: @~/.claude/account.md (template at `global/account.md`). If it's
missing, has an unresolved "run `...`" placeholder, or a fact may have changed
(new lab, group, or partition), **invoke the `account-setup` skill first** — it
also resolves the lab-group placeholder in `~/.claude/settings.local.json`.
Never resolve account facts into this file.

If `account.md`'s **Managed tier present** field reads `no`, FASRC cluster
policy is **not** in this session's context. Say so plainly before doing cluster
work, rather than proceeding as though it were loaded.

## Where am I?
Cannon login nodes are `bosloginXX`/`holyloginXX`; compute nodes are
`holy8aNNNNN` (naming varies by partition and hardware). Tell them apart with
`hostname`, or by whether `$SLURM_JOB_ID` is set. **A hostname matching
neither — a lab's own private login/analysis node like `holybioinf` — is not
automatically compute.** Check `account.md`'s "Private/dedicated nodes" section
or ask; see the `cannoncluster` skill's "Where am I?" section before assuming
either branch.

## Before any cluster work
**Read the `cannoncluster` skill before any SLURM command, `module` load,
allocation, job script, quota or storage-tier decision, data transfer, or
environment setup** — a standing instruction, not only for sessions where it
surfaces on its own. The job mechanics below are restated here because they
must hold even when the skill never loads.

- **Anything that must run unattended or survive an SSH disconnect goes through
  `sbatch`.** Never background it inside a `salloc` with `nohup`/`setsid`/`&`;
  that orphans a shell-attached allocation instead of submitting a real batch
  job, and it still dies when the allocation expires. `salloc` is for brief,
  actively-attended interactive and debug work only.
- **A job ID is not a running job.** `sbatch` returning, and `squeue` showing
  the job queued, don't mean it's progressing — check once with
  `scontrol show job <id>`'s `Reason`/`StartTime`. See `references/partitions.md`
  in the `cannoncluster` skill for what the values mean and how to fix a
  deferral in place.
- **Never guess per-partition resource limits.** Set `-t`/`--mem`/`-c`/`--gpus`
  from the official tables (Cannon
  https://docs.rc.fas.harvard.edu/kb/running-jobs/.md#Slurm_Partitions · FASSE
  https://docs.rc.fas.harvard.edu/kb/fasse/.md#SLURM_and_Partitions), sized to
  the actual workload — never reused across partitions or pasted in as a
  starting value. The ceiling alone isn't sufficient: a maintenance reservation
  can silently defer a job that fits under it. See `references/partitions.md`
  before setting `-t`.
- **Never guess this account's default partition or storage-tier paths** —
  they're resolved per-account facts. Read them from `~/.claude/account.md`
  rather than re-deriving them each session.

## Git
**Default to branch → commit → push the branch → open a PR** for any change to
a repo with a remote. Never commit directly to `main`/`master` unless I
explicitly say to skip that (e.g. a solo scratch repo with no remote or
collaborators). Mechanics: the skill's `references/git-on-cannon.md`.

## Environments and shell hygiene
- **Don't set up an environment or install software from memory.** Follow
  FASRC's page for the language actually in use — the `cannoncluster` skill
  lists the per-language pages plus the general and Lmod entry points. Manager
  choice (conda/mamba vs. `uv`/venv) is a per-account or per-lab preference:
  check `account.md` for a standing mandate; absent one, ask rather than
  picking.
- **Keep `conda init`/`source activate` out of `~/.bashrc` and
  `~/.bash_profile`.** Activating an environment in a login file reorders `PATH`
  for every shell, including every batch job, so `sbatch` scripts silently run
  in the wrong environment. This does *not* generalise to every login-file edit:
  FASRC's own Juliaup install adds itself to `~/.bashrc` and that's fine.
  Putting one binary on `PATH` is safe; activating an environment is not.

## This account's own gates
**The managed tier gates nothing** — it is deny-only, because a managed `ask`
rule is a capability no non-interactive run can ever use. Everything FASRC
permits an ordinary user to do is left here, to my own settings. Always ask
first:
- **Any package install** — show me what's being installed.
- **`git push` to `main`/`master`**, and any `git push --force` /
  `--force-with-lease`.
- **`rm -rf`**, and `chmod`/`chown`.
- **Any `curl`/`wget` invocation**, piped to a shell or not.
- **Data movement off the cluster** — `ssh`, `scp`, `rsync`, `globus`,
  `rclone`. (`ssh` to a compute node running my own job is a documented FASRC
  workflow, not an exception to this; approve it and move on.)
- **`apptainer`/`singularity` `exec`/`run`** — a container can bind-mount host
  paths and run arbitrary code inside itself, beyond what the command text
  shows.
- **Network tools** — `nc`/`ncat`/`netcat`, `telnet`, `ftp`, `sshpass`.

These are preferences, not policy. In an unattended run under my own
automation I may lift any of them; nothing here is a security boundary.

And one personal security rule the managed tier doesn't cover: **do NOT use
`~/.git-credentials` or any global git credential helper**
(`credential.helper=store`/`cache`/etc.) even if one is configured — it's
reserved for my own interactive shell use. Authenticate each git operation
explicitly instead, e.g. a PAT read from a dedicated store and passed inline,
per `references/claude-code-github-pat-setup.md` in the `cannoncluster` skill.

## Workspace Hygiene
FASRC storage is shared and quota-capped, not a personal disk — clutter eats a
lab-wide quota, sits in group-visible directories, and at volume degrades
filesystem performance. See `references/filesystems.md` and
`references/gotchas.md` in the `cannoncluster` skill for quota numbers.
- Don't leave stray files behind: scratch scripts, one-off test files,
  editor/IDE config (`.vscode/`, `.idea/`), shell rc files, or job logs written
  to the wrong place. Clean them up before ending a task, or put them under a
  path the project already uses (e.g. `logs/`) and say so.
- Know where a command's output lands before running it — `-o`/`-e` in
  `sbatch`, redirects in `nohup`, a script's own output-dir argument. Don't let
  it default to wherever the shell happens to be `cd`'d.
- This applies to `$HOME` and any project working tree, not just scratch tiers.
