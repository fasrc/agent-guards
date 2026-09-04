# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repository is

`agent-guards` is **not a software project** — it has no build, lint, or test tooling, and none should be invented. It's a collection of governance/guardrail templates that configure how Claude Code (and other agentic AI tools) behave when operating for FAS RC (Harvard Research Computing) users, primarily on the Cannon cluster (and, where noted, FASSE). The "product" of this repo is Markdown/JSON/shell files that get copied or symlinked into a user's `~/.claude/` or into a specific project's repo root — not code that runs on its own.

When editing here, the audience is a *future Claude Code session reading these files as its own instructions*, not an end user reading documentation. Write for that audience: concrete, imperative, unambiguous.

## Structure

- `global/` — templates for **account-wide** configuration, meant to land in a user's `~/.claude/`:
  - `global/CLAUDE.md` — template for `~/.claude/CLAUDE.md`. Marked with a first-run discovery pass: placeholders like `whoami`/`groups`/`spart` output are meant to be resolved once per account and the results written back into the file, so later sessions read concrete facts instead of re-deriving them (see the `> Template for...` header in the file).
  - `global/settings.json` — baseline Claude Code settings (telemetry disabled, MCP servers denied by default, `disableBypassPermissionsMode`). This is the security-conservative default, not per-user.
  - `global/settings.local.json` — example permission allow/deny lists (e.g. denies `env`/`printenv`/`set`, denies reading `.env`/`secrets/**`/`~/.ssh/**`, denies `rm -rf *`/`sudo *`). Contains placeholder paths (`<your_lab>`) that must be filled in per account — don't treat the placeholders as literal.
  - `global/skills/cannoncluster/` — the maintained skill for Cannon/FASSE mechanics (SLURM, Lustre filesystem tiers/quotas, module loading, git/GitHub setup, disconnect-resilient jobs, common gotchas). `references/` holds deeper per-topic docs, `scripts/` holds two standalone, dependency-free bash helpers (`check_quota.sh`, `tally_claude_users.sh`), `templates/` holds ready-to-edit `sbatch` job scripts.
- `per-project/` — `per-project/CLAUDE.md`, a template for a **single project's** root `CLAUDE.md` on Cannon (build/test/lint tooling, entry points, data locations, container definitions). Explicitly not for `$HOME`-style ad hoc working directories.

## The two-tier CLAUDE.md model

This repo encodes a specific architecture for how Claude Code guidance should be layered, and edits should preserve it:

1. **Global (`~/.claude/CLAUDE.md`)** is the source of truth for account identity (user/groups/cluster), storage defaults, Python environment policy, and the security rules / approval gates. It governs *every* project the account touches.
2. **Per-project (`<repo>/CLAUDE.md`)** must follow, never contradict, the global file. If a project genuinely needs to diverge (different default partition, different storage tier), the per-project file states the exception explicitly rather than letting behavior silently drift — see the "Follows global guidance" section of `per-project/CLAUDE.md`. A per-project rule that is *stricter* than global/skill guidance (e.g. requiring wrapper scripts instead of the hand-rolled commands the skill demonstrates) is not a contradiction and needs no exception-statement — only a rule that *loosens* a global restriction, or forbids something global guidance requires, is a genuine conflict.
3. **The `cannoncluster` skill** is the single maintained reference for SLURM/filesystem/git mechanics. Both CLAUDE.md tiers are expected to point to it rather than duplicate its content — if you find cluster-mechanics detail drifting into either CLAUDE.md template, move it into the skill instead.

Reconcile divergences by editing the global file / skill, not by letting per-project copies quietly disagree.

## Conventions to preserve when editing

- **Security rules and approval gates are load-bearing, not boilerplate.** Both `global/CLAUDE.md` and `global/settings.local.json` independently encode the same denials (no reading `.env`/`secrets/`/SSH keys without being asked, no `env`/`printenv`/`set`, confirmation required for `rm -rf`/`sudo`/`chmod`/`chown`/pipe-to-shell/remote transfers/package installs). If you change one, update the other so the prose policy and the enforced permissions list stay in sync.
- **FASSE vs. Cannon separation is a hard rule, repeated deliberately** in `global/CLAUDE.md` and the skill: FASSE is a physically separate Level-3 environment, and Level-3 data must never cross to Cannon or back. Don't collapse this into a single "cluster" concept when editing either file.
- **Don't state FASRC policy from memory.** `global/CLAUDE.md` has a section specifically warning against asserting quota/retention/security policy without checking the current `docs.rc.fas.harvard.edu/kb/policy-*` page — this repo previously shipped a netscratch `touch`-to-dodge-purge suggestion that turned out to violate actual FASRC policy. Any new guidance about cluster policy added here should link to the authoritative docs rather than assert the rule directly.
- **Placeholders are intentional.** Angle-bracket tokens (`<your_lab>`, `<lab_group>`, `<ENV>`, `<PATH>`) and `> Template for...` blockquote instructions mark first-run discovery steps meant to be resolved once and written back with concrete values — don't "fix" them by inventing generic defaults that apply to no one.
