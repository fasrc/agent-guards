---
name: account-setup
description: Runs the discovery pass that resolves ~/.claude/account.md (identity, FASSE access, managed-tier presence, default SLURM partition, storage-tier paths, environment-manager preference, private/dedicated node posture) and the <your_lab> placeholder in ~/.claude/settings.local.json. Use whenever ~/.claude/account.md is missing, still has an unresolved "run `...`" placeholder in any bullet, or a resolved fact may be stale — the user mentions switching labs or groups, a new default partition, a newly purchased storage tier, or working from a lab's own login/analysis host not yet listed under "Private/dedicated nodes".
---

# Resolving `~/.claude/account.md`

This skill drives the first-run (or re-run) discovery pass for
`~/.claude/account.md`, the per-account facts file FAS RC Cannon/FASSE's
`~/.claude/CLAUDE.md` imports automatically. It owns the *how* —
orchestration, commands, and the `<your_lab>` substitution mechanic.
`global/account.md`'s own bullets (Identity / FASSE access / Defaults /
Private nodes) remain the source of truth for *what* to record and any
account/lab-specific judgment call written into them (e.g. whether to
prefer a privileged partition, which paid storage tier a lab has) — this
skill doesn't duplicate or override that reasoning, only drives the
process of resolving it.

## When to run this

- `~/.claude/account.md` doesn't exist yet — create it from this repo's
  `global/account.md` template.
- Any bullet in it still reads as a placeholder or a "run `...`"
  instruction instead of a resolved value.
- A resolved fact may have changed: the user mentions a new lab, new
  group, a new default partition, a newly purchased storage tier, or
  working from a lab's own private/dedicated login or analysis host not
  yet listed under "Private/dedicated nodes".
- `~/.claude/settings.local.json` still contains the literal
  `<your_lab>` placeholder (template at `global/settings.local.json` in
  the `agent-guards` repo).

## Steps

1. Work through `~/.claude/account.md` section by section (Identity →
   FASSE access → Managed tier → Defaults → Private/dedicated nodes).
   For each bullet,
   run its discovery command (`whoami`/`id -u`, `groups`/`id -Gn $USER`,
   `spart`, `quota <path>`/`quota -g <group> <path>`, etc.) and follow
   any judgment-call instruction already written into that bullet (e.g.
   asking the lab/PI about a privileged partition or a paid storage
   tier) — don't invent an answer for a judgment call the file says to
   ask about.
2. Write each resolved value directly into its bullet, replacing the
   "run `...`" instruction text with the concrete result — don't leave
   both the instruction and the answer in the file.
3. If the primary lab group resolved for the first time, or changed,
   substitute it for the literal `<your_lab>` in
   `~/.claude/settings.local.json` — a pure find-and-replace on that one
   placeholder, never a chance to add, remove, or otherwise change any
   other permission entry in that file.
4. Never copy resolved values back into `agent-guards`' own
   `global/account.md` or `global/CLAUDE.md` templates in the repo —
   those must stay placeholder'd (or, for `global/CLAUDE.md`, identical
   for every unprivileged account) regardless of what gets resolved for
   this account.

## The "Managed tier" bullet is load-bearing

`~/.claude/CLAUDE.md` deliberately carries **no** FASRC cluster policy — it
assumes `/etc/claude-code/CLAUDE.md` supplies it. The `Managed tier present`
bullet records whether that assumption actually holds
(`ls /etc/claude-code/CLAUDE.md`). Resolve it honestly: if it's `no`, the
session genuinely has no policy tier, and `~/.claude/CLAUDE.md` tells Claude to
say so before doing cluster work. Don't record `yes` optimistically, and re-run
this one check when the user works from a node class they haven't used before.

## Re-running after something changes

This isn't first-run-only. Re-invoke this skill whenever a fact might
have changed (switched labs, new group, a different default partition,
a newly purchased storage tier) — re-run only the affected discovery
command and update that one bullet, not the whole file.
