# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repository is

`agent-guards` is **not a software project** — it has no build, packaging, or test-framework tooling, and none should be invented. It's a collection of governance/guardrail templates that configure how Claude Code (and other agentic AI tools) behave when operating for FAS RC (Harvard Research Computing) users, primarily on the Cannon cluster (and, where noted, FASSE). The "product" of this repo is Markdown/JSON/shell files that get copied or symlinked into a user's `~/.claude/` or into a specific project's repo root — not code that runs on its own.

**One carve-out, deliberately narrow: validation of the templates themselves is permitted.** The ban above is on treating the templates as software to build, package, and unit-test — don't add `npm`/`pytest`/build scaffolding for a product that isn't a program. It is *not* a ban on checking that the templates are internally consistent, correctly anchored, and placed where Claude Code actually reads them. That checking **is** the governance work this repo exists to do, and it has repeatedly failed when left to human attention: three defects shipped and were caught by someone reading carefully rather than by any process — the relative-anchored `Read(.env)` denies (PR #36), `allowManagedPermissionRulesOnly` voiding the entire user permission tier (PR #68), and `disableBypassPermissionsMode` sitting at a top level where the schema silently ignores it (PR #69). `docs/managed-deployment-proposal.md` commits in writing, to FASRC staff, to having this validation in CI before asking anyone to deploy; that commitment is honourable under this carve-out and was not under the previous blanket wording.

The line to hold: a check that answers *"does this template say what we think it says, and will Claude Code read it?"* is in scope. Anything that compiles, bundles, publishes, or exercises runtime behaviour is not.

When editing here, the audience is a *future Claude Code session reading these files as its own instructions*, not an end user reading documentation. Write for that audience: concrete, imperative, unambiguous.

## Structure

- `global/` — templates for **account-wide** configuration, meant to land in a user's `~/.claude/`:
  - `global/CLAUDE.md` — a fixed, universal standard for `~/.claude/CLAUDE.md`. Its content is intentionally identical for every unprivileged FAS RC account on Cannon and FASSE: cluster policy, security rules, and approval gates that are true regardless of who's using it. It has no placeholders and no first-run discovery pass — it imports `~/.claude/account.md` (`@~/.claude/account.md`) for anything account-specific rather than baking those facts in.
  - `global/account.md` — template for `~/.claude/account.md`, the per-account counterpart to `global/CLAUDE.md`. This is where the first-run discovery pass lives: placeholders like `whoami`/`groups`/`spart` output are meant to be resolved once per account and the results written back into the file, so later sessions read concrete facts (identity, FASSE status, default partition, storage paths) instead of re-deriving them every time. `global/CLAUDE.md` imports this file automatically; keep resolved values here, never in `global/CLAUDE.md` itself.
  - `global/settings.json` — baseline Claude Code settings (telemetry disabled, MCP servers denied by default, `disableBypassPermissionsMode`), **plus the universal permission `allow`/`ask`/`deny` lists**: the `deny` set (`sudo`, root-only package managers, `env`-`printenv`-`set`, and reads of `.env`-`secrets/**`-`~/.ssh/**`-`~/.aws/**`-`~/.kube/**`-`~/.gnupg/**`-`~/.git-credentials`), the `ask` set mirroring `global/CLAUDE.md`'s Approval Gates (`rm -rf`/`chmod`/`chown`, any `curl`/`wget` invocation, `ssh`/`scp`/`rsync`/`rclone`, user-level package installs, `git push` to `main`/`master` or force-push), and the handful of `allow` entries safe for any account (`module --version`/`module avail *`, `WebFetch(docs.rc.fas.harvard.edu)`, `git diff *`/`git status`, and a broad `Read(//n/holylabs/**)` — Unix group permissions already gate what's actually readable per lab, so this only avoids a redundant confirmation prompt). No placeholders; identical for every unprivileged account, same as `global/CLAUDE.md`.
  - `global/settings.local.json` — the per-account counterpart to `global/settings.json`, mirroring `global/account.md`'s role: holds only the permission entries that genuinely vary per account (currently `Read(//n/netscratch/<your_lab>/**)`). `<your_lab>` is resolved by the same discovery pass that fills in `account.md` (see `global/account.md`'s blockquote, which is its sole home — `global/CLAUDE.md` retains only a bootstrap line for the case where `~/.claude/account.md` doesn't exist yet and the `@`-import silently resolves to nothing) — a pure text substitution of the primary lab group, never a chance to add/remove other permission entries. Don't hand-fill it separately or treat it as literal.
  - `global/skills/cannoncluster/` — the maintained skill for Cannon/FASSE mechanics (SLURM, FASRC storage-tier and quota mechanics, module loading, environment setup per language, data transfer, FASRC docs/VPN/OOD links, git/GitHub setup, disconnect-resilient jobs, common gotchas). Deployed to `~/.claude/skills/cannoncluster/`. Unlike the `CLAUDE.md` files it is loaded **on demand**, gated by `SKILL.md`'s `description` frontmatter — so it is the right home for mechanics and reference material, and the wrong home for a rule that must fire regardless (see "The three-layer model" below). `references/` holds deeper per-topic docs, `scripts/` holds two standalone, dependency-free bash helpers (`check_quota.sh`, `tally_claude_users.sh`), `templates/` holds ready-to-edit `sbatch` job scripts.
- `per-project/` — templates for a **single project's** own repo:
  - `per-project/CLAUDE.md` — a template for that project's root `CLAUDE.md` on Cannon (build/test/lint tooling, entry points, data locations, container definitions). Explicitly not for `$HOME`-style ad hoc working directories.
  - `per-project/settings.json` — template for that project's own `<repo>/.claude/settings.json` (shared/checked into the project's repo, unlike the personal `.claude/settings.local.json`). Holds permission entries specific to that project's own tooling (currently an illustrative `Bash(pytest *)` — swap for whatever the project's actual test/lint/build invocation is, matching its `per-project/CLAUDE.md` "Overview" section).

## The three-layer model

This repo encodes a specific architecture for how Claude Code guidance should be layered, and edits should preserve it: **Universal**, **Account**, and **Project** — the same three layers `README.md` describes, applied to both `CLAUDE.md` and `settings.json`.

1. **Universal** — `global/CLAUDE.md` (deployed as `~/.claude/CLAUDE.md`),
   `global/settings.json`, and the `cannoncluster` skill
   (`global/skills/cannoncluster/`). The source of truth for cluster
   policy, security rules, approval gates, and the enforced permission
   allow/ask/deny lists behind them — a fixed standard, identical across
   every unprivileged account, that governs *every* project the account
   touches. No placeholders; never edited per account or per project.
2. **Account** — `global/account.md` (deployed as `~/.claude/account.md`,
   imported automatically via `@~/.claude/account.md`) and
   `global/settings.local.json`. Holds the facts and permission entries
   that genuinely vary per account (identity, FASSE status, default
   partition, storage-tier paths, environment-manager preference),
   resolved once per account rather than hardcoded into the Universal
   layer.
3. **Project** — `per-project/CLAUDE.md` (deployed as `<repo>/CLAUDE.md`
   at the root of a project's own repo) and `per-project/settings.json`.
   Must follow, never contradict, the Universal layer. If a project
   genuinely needs to diverge (different default partition, different
   storage tier), the per-project file states the exception explicitly
   rather than letting behavior silently drift — see the "Follows global
   guidance" section of `per-project/CLAUDE.md`. A per-project rule that
   is *stricter* than global/skill guidance (e.g. requiring wrapper
   scripts instead of the hand-rolled commands the skill demonstrates) is
   not a contradiction and needs no exception-statement — only a rule
   that *loosens* a global restriction, or forbids something global
   guidance requires, is a genuine conflict.

Reconcile divergences by editing `global/CLAUDE.md`, `global/account.md`,
or the skill — not by letting per-project copies quietly disagree. Keep
new permission entries in the layer that matches where the corresponding
`CLAUDE.md` guidance would live, not bundled into whichever settings
file happens to be open.

## Conventions to preserve when editing

- **`CLAUDE.md` is always loaded; the skill is not. Don't "deduplicate" a rule into the skill.** A rule that lives *only* in `global/skills/cannoncluster/` silently stops firing in sessions that don't look Cannon-shaped — commit `def7971` is the precedent, where the branch → PR default lived only in `references/git-on-cannon.md` and so missed the light-editing-then-commit session it matters most for. Overlap between `global/CLAUDE.md` and the skill is therefore often deliberate redundancy, not waste. Mechanics, recipes, and lookup URLs belong in the skill; rules whose failure is silent, delayed, or not cluster-shaped stay in `global/CLAUDE.md`, with their rationale attached — a bare imperative is easier to reason around than one that says what breaks.
- **Security rules and approval gates are load-bearing, not boilerplate — and each prose section maps to its own permissions array.** `permissions` has three arrays, evaluated `deny` → `ask` → `allow` (first match wins), and `global/CLAUDE.md`'s two policy sections map one-to-one onto the first two:
  - `## Security Rules` ("do NOT … unless I ask") → **`deny`**. Reads of `.env`/`secrets/**`/`~/.ssh`/`~/.aws`/`~/.kube`/`~/.gnupg`/`~/.git-credentials`, and `env`/`printenv`/`set`. Deny is absolute — an allow rule cannot carve an exception out of it — so only put things here that should never happen.
  - `## Approval Gates — Always Ask First` → **`ask`**, never `deny`. A gate means "prompt me"; filing it under `deny` turns it into "never, even if I say yes". `ask` also prompts every time even when a narrower `allow` matches, so a gate here can't be silently retired by one "don't ask again".
  - Routine, obviously-safe operations → **`allow`**.

  If you change one side, update the other. Two things that make this mapping subtler than it looks, both worth preserving:
  - **Some gates belong in `deny` because approving them is meaningless on an unprivileged account.** `sudo`, `dnf`/`yum`/`rpm` need root, which this account will never have, so there is nothing a prompt could usefully ask. Don't "fix" them into `ask` for symmetry with the prose.
  - **A Bash rule matches the command text Claude writes, so it is not a security boundary around a program.** `Bash(curl *)` misses `/usr/bin/curl` and `sh -c 'curl …'`; `Bash(rm -rf *)` and `Bash(git push *main*)` have the same limit plus their own evasions (e.g. `git push` with no args resolving to main via upstream tracking) — see the `ask`/`sandbox`/`hooks` entries in `global/settings.json` for what's covered and `global/hooks/git-push-main-check.sh` for the one case that needs runtime state instead of a glob. Real filesystem/network enforcement is sandboxing; to inspect full command text with your own logic, use a `PreToolUse` hook. Don't describe these rules as if they were airtight.
- **FASSE vs. Cannon separation is a hard rule, repeated deliberately** in `global/CLAUDE.md` and the skill: FASSE is a physically separate Level-3 environment, and Level-3 data must never cross to Cannon or back. Don't collapse this into a single "cluster" concept when editing either file.
- **Don't state FASRC policy from memory.** `global/CLAUDE.md` has a section specifically warning against asserting quota/retention/security policy without checking the current `docs.rc.fas.harvard.edu/kb/policy-*` page — this repo previously shipped a netscratch `touch`-to-dodge-purge suggestion that turned out to violate actual FASRC policy. Any new guidance about cluster policy added here should link to the authoritative docs rather than assert the rule directly.
- **Placeholders are intentional — but only in files meant to vary per account/project.** Angle-bracket tokens (`<your_lab>`, `<lab_group>`, `<ENV>`, `<PATH>`) and `> Template for...` blockquote instructions in `global/account.md`, `per-project/CLAUDE.md`, `global/settings.local.json`, and `per-project/settings.json` mark first-run discovery steps meant to be resolved once and written back with concrete values — don't "fix" them by inventing generic defaults that apply to no one. `global/CLAUDE.md` and `global/settings.json` are the exception: both are deliberately placeholder-free and must stay identical across every unprivileged account — anything that would otherwise need a placeholder there belongs in `global/account.md` (for `CLAUDE.md` facts) or `global/settings.local.json` (for permission entries) instead.
