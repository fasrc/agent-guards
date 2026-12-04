---
name: o2cluster
description: Agent-specific mechanics for working on HMS O2, Harvard Medical School's research cluster — where to find current O2 facts (llms.txt), sbatch job templates, and git/GitHub from inside a Claude Code session (HTTPS + fine-grained PAT, because SSH auth doesn't work in the sandbox). Use before writing a job script, choosing a partition or storage path, setting up an environment, or doing any git push/pull/clone/PR work in a repo on O2 — even if the user doesn't say "O2".
---

# Working on HMS O2

This skill deliberately does **not** copy the O2 documentation. Partitions,
limits, storage tiers, quotas, purge rules, and software change; a copy here
would drift. It holds only what the O2 docs won't tell an agent.

## O2 facts: read the docs, don't recall them

Start from O2's documentation index for agents, `<TODO: llms.txt URL>`, and
read only the pages the task needs — fetch the index once per session; never
crawl the wiki. If the docs don't answer the question, say so and refer the
user to `<TODO: HMS RC support contact>`. Account-specific facts (Slurm
account, default partition, storage paths) are in `~/.claude/account.md`.

## Job scripts

Start from [`templates/cpujob.sbatch`](templates/cpujob.sbatch) or
[`templates/gpujob.sbatch`](templates/gpujob.sbatch), never a blank file.
Always set `-p`, `-c`, `--mem`, and `-t` explicitly, sized from a small test
run (`sacct`/`seff` on it) — never a partition's maximums. For brief attended
work: `srun --pty -p interactive -t 0-1:00 -c 1 --mem=2G /bin/bash`. For
Jupyter, RStudio, or VS Code, point the user to Open OnDemand
(https://o2portal.rc.hms.harvard.edu).

## Git and GitHub

- [`references/git-on-o2.md`](references/git-on-o2.md) — the sandbox gotcha
  (SSH-based git auth can't work from inside Claude Code), which git/`gh`
  operations need the user's confirmation, PR workflow, and where to keep
  repos on O2.
- [`references/claude-code-github-pat-setup.md`](references/claude-code-github-pat-setup.md)
  — the canonical HTTPS + fine-grained PAT setup: storing the token,
  passing it inline per operation, and the `.git/config` gotchas.

## Verifying a deployment

[`references/testing.md`](references/testing.md) — the pre-deployment
checklist for these guardrail templates (settings merge, prompt friction,
hook edge cases). For whoever deploys this harness, not routine sessions.
