# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repository is

`agent-guards` is **not a software project** — it has no build, packaging, or test-framework tooling, and none should be invented. It's a collection of governance/guardrail templates that configure how Claude Code (and other agentic AI tools) behave when operating for FAS RC (Harvard Research Computing) users, primarily on the Cannon cluster (and, where noted, FASSE). The "product" of this repo is Markdown/JSON/shell files that get copied or symlinked into a user's `~/.claude/` or into a specific project's repo root — not code that runs on its own.

**One carve-out, deliberately narrow: validation of the templates themselves is permitted.** The ban above is on treating the templates as software to build, package, and unit-test — don't add `npm`/`pytest`/build scaffolding for a product that isn't a program. It is *not* a ban on checking that the templates are internally consistent, correctly anchored, and placed where Claude Code actually reads them. That checking **is** the governance work this repo exists to do, and it has repeatedly failed when left to human attention: three defects shipped and were caught by someone reading carefully rather than by any process — the relative-anchored `Read(.env)` denies (PR #36), `allowManagedPermissionRulesOnly` voiding the entire user permission tier (PR #68), and `disableBypassPermissionsMode` sitting at a top level where the schema silently ignores it (PR #69). `docs/managed-deployment-proposal.md` commits in writing, to FASRC staff, to having this validation in CI before asking anyone to deploy; that commitment is honourable under this carve-out and was not under the previous blanket wording.

The line to hold: a check that answers *"does this template say what we think it says, and will Claude Code read it?"* is in scope. Anything that compiles, bundles, publishes, or exercises runtime behaviour is not.

When editing here, the audience is a *future Claude Code session reading these files as its own instructions*, not an end user reading documentation. Write for that audience: concrete, imperative, unambiguous.

## Structure

- `etc/claude-code/` — templates for the **managed (organization) tier**, mirroring the real path `/etc/claude-code/` on a Cannon/FASSE node. Deployed by FASRC staff via config management, not copied by a user:
  - `etc/claude-code/CLAUDE.md` — the FASRC cluster-policy floor. Loads before every user and project `CLAUDE.md` and **cannot be excluded** by `claudeMdExcludes`, so it is the only instruction file guaranteed to reach a user who has no `~/.claude/` at all — which is most of them. It must therefore be **complete and standalone**: account posture, FASSE separation, AUP/DUA obligations, shared-infrastructure rules, policy-verification links, permission semantics, and untrusted-content handling. It uses **no `@`-imports**, deliberately: whether an import inside a managed file resolves per-user is undocumented, and nothing here should depend on the answer.
  - `etc/claude-code/managed-settings.json` — the enforced `deny`/`ask` arrays, `permissions.disableBypassPermissionsMode`, the `env` telemetry pins, and `deniedMcpServers`. This, not the managed `CLAUDE.md`, is the actual boundary; see "Managed CLAUDE.md is guidance, not enforcement" below. **Unlike the two `CLAUDE.md` files, this one deliberately duplicates the user tier** — see "Settings mirror, instructions don't" below.
- `global/` — templates for **account-wide** configuration, meant to land in a user's `~/.claude/`:
  - `global/CLAUDE.md` — the account standard for `~/.claude/CLAUDE.md`, identical for every unprivileged FAS RC account. It deliberately carries **no FASRC cluster policy** — that is managed-tier content, and restating it here is the double-documentation failure this split exists to prevent. What lives here instead: the `account.md` import, the login-vs-compute hostname test, the `cannoncluster` skill trigger, job-launch mechanics, git branch→PR default, environment/shell hygiene, the two approval gates managed deliberately omits (package install, `git push` to main/force), the personal credential-helper rule, and workspace hygiene.
  - `global/account.md` — template for `~/.claude/account.md`, the per-account counterpart to `global/CLAUDE.md`. This is where the first-run discovery pass lives: placeholders like `whoami`/`groups`/`spart` output are meant to be resolved once per account and the results written back into the file, so later sessions read concrete facts (identity, FASSE status, default partition, storage paths) instead of re-deriving them every time. `global/CLAUDE.md` imports this file automatically; keep resolved values here, never in `global/CLAUDE.md` itself.
  - `global/settings.json` — baseline Claude Code settings (telemetry disabled, the `filesystem`/`shell`/`puppeteer` MCP servers denied, `disableBypassPermissionsMode`), **plus the universal permission `allow`/`ask`/`deny` lists**: the `deny` set (`sudo`, root-only package managers, `env`-`printenv`-`set`, and reads of `.env`-`secrets/**`-`~/.ssh/**`-`~/.aws/**`-`~/.kube/**`-`~/.gnupg/**`-`~/.git-credentials`), the `ask` set — which, since the managed tier became deny-only, is **entirely user-tier**: `rm -rf`, `chmod`/`chown`, any `curl`/`wget` invocation, `ssh`/`scp`/`rsync`/`globus`/`rclone`, `apptainer`/`singularity` `exec`/`run`, the `nc`/`telnet`/`ftp`/`sshpass` network tools, plus user-level package installs and `git push` to `main`/`master` or force-push — and the handful of `allow` entries safe for any account (`module --version`/`module avail *`, `WebFetch(docs.rc.fas.harvard.edu)`, `git diff *`/`git status`, and a broad `Read(//n/holylabs/**)` — Unix group permissions already gate what's actually readable per lab, so this only avoids a redundant confirmation prompt). No placeholders; identical for every unprivileged account, same as `global/CLAUDE.md`.
  - `global/settings.local.json` — the per-account counterpart to `global/settings.json`, mirroring `global/account.md`'s role: holds only the permission entries that genuinely vary per account (currently `Read(//n/netscratch/<your_lab>/**)`). `<your_lab>` is resolved by the same discovery pass that fills in `account.md` (see `global/account.md`'s blockquote, which is its sole home — `global/CLAUDE.md` retains only a bootstrap line for the case where `~/.claude/account.md` doesn't exist yet and the `@`-import silently resolves to nothing) — a pure text substitution of the primary lab group, never a chance to add/remove other permission entries. Don't hand-fill it separately or treat it as literal.
  - `global/skills/cannoncluster/` — the maintained skill for Cannon/FASSE mechanics (SLURM, FASRC storage-tier and quota mechanics, module loading, environment setup per language, data transfer, FASRC docs/VPN/OOD links, git/GitHub setup, disconnect-resilient jobs, common gotchas). Deployed to `~/.claude/skills/cannoncluster/`. Unlike the `CLAUDE.md` files it is loaded **on demand**, gated by `SKILL.md`'s `description` frontmatter — so it is the right home for mechanics and reference material, and the wrong home for a rule that must fire regardless (see "The three-layer model" below). `references/` holds deeper per-topic docs, `scripts/` holds two standalone, dependency-free bash helpers (`check_quota.sh`, `tally_claude_users.sh`), `templates/` holds ready-to-edit `sbatch` job scripts.
- `per-project/` — templates for a **single project's** own repo:
  - `per-project/CLAUDE.md` — a template for that project's root `CLAUDE.md` on Cannon (build/test/lint tooling, entry points, data locations, container definitions). Explicitly not for `$HOME`-style ad hoc working directories.
  - `per-project/settings.json` — template for that project's own `<repo>/.claude/settings.json` (shared/checked into the project's repo, unlike the personal `.claude/settings.local.json`). Holds permission entries specific to that project's own tooling (currently an illustrative `Bash(pytest *)` — swap for whatever the project's actual test/lint/build invocation is, matching its `per-project/CLAUDE.md` "Overview" section).

## The four-layer model

This repo encodes a specific architecture for how Claude Code guidance should be layered, and edits should preserve it: **Managed**, **Universal**, **Account**, and **Project**, applied to both `CLAUDE.md` and `settings.json`.

0. **Managed** — `etc/claude-code/CLAUDE.md` and
   `etc/claude-code/managed-settings.json`, deployed by FASRC staff to
   `/etc/claude-code/` on Cannon and FASSE. The source of truth for
   **FASRC policy**: what the institution requires of every agent on its
   clusters, whether or not that account has configured anything. Loads
   before every other tier and cannot be excluded. **Nothing below this
   layer may restate its content** — see "One rule, one tier" below.
1. **Universal** — `global/CLAUDE.md` (deployed as `~/.claude/CLAUDE.md`),
   `global/settings.json`, and the `cannoncluster` skill
   (`global/skills/cannoncluster/`). The account standard: job-launch
   mechanics, workflow defaults, and the permission entries the managed
   tier deliberately leaves to personal preference. Identical across
   every unprivileged account, no placeholders — but **not** a second
   copy of cluster policy. It assumes the Managed layer is present and
   says so when `account.md` reports it isn't.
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

### One rule, one tier

`/etc/claude-code/CLAUDE.md` and `~/.claude/CLAUDE.md` are **both always
loaded, in every session**. A rule written into both is pure context cost paid
by every user on every turn, and a second place for the rule to drift. So:
**if the managed tier states it, no lower tier restates it.** When adding a
rule, ask whether it is FASRC policy (→ managed) or this account's mechanics
and preferences (→ `global/`). The answer is rarely ambiguous; where it is,
prefer managed, because that is the tier that reaches users with no
configuration at all.

This is the opposite of the `CLAUDE.md`-vs-skill rule below, and deliberately
so: the skill is *conditionally* loaded, so duplicating into it buys guaranteed
delivery. The managed tier is *unconditionally* loaded, so duplicating into it
buys nothing.

The dependency this creates is real and has one mitigation: `account.md`'s
**Managed tier present** field. If it reads `no`, `global/CLAUDE.md` instructs
Claude to say the policy tier is absent rather than proceeding as if it were
loaded. Don't remove that safety valve while slimming anything.

### Settings mirror, instructions don't

"One rule, one tier" governs the `CLAUDE.md` files **only**. Do not carry it into
the `settings.json` files. The rationale is context cost, and settings never enter
context — duplication there is free at runtime, and Anthropic's merge semantics
make it strictly safer: list keys "combine the entries from every source" and lock
keys "apply the strictest value any source sets". A node that missed the config
run still has the user-tier denies.

So the settings invariant is **managed ⊆ user**: every entry in
`etc/claude-code/managed-settings.json` also appears in `global/settings.json`,
while the user tier additionally carries workflow-preference entries (package
installs, the `git push` target) and the whole `allow` array. Check the subset
relationship, never equality.

**Read a managed-only key's full reference entry before activating it.** "Inert at
the user tier" does not imply "correct once promoted". `allowManagedMcpServersOnly`
is the worked example: it reads as a narrow MCP allowlist lock, but it locks to
`managedMcpServers` — a key this repo never defined — and suppresses
`deniedMcpServers` in every lower tier. Promoting it would have blocked all MCP
cluster-wide and disabled the denies beside it. It was removed instead.

### Managed CLAUDE.md is guidance, not enforcement

Anthropic's docs are explicit: *"Settings rules are enforced by the client
regardless of what Claude decides to do. CLAUDE.md instructions shape Claude's
behavior but are not a hard enforcement layer."* A user `CLAUDE.md` loads
*after* managed and can contradict it, and a session started with CLAUDE.md
loading off drops the managed content too. The `claudeMd` key in
`managed-settings.json` does not fix this — it documents its precedence as
"same as a managed CLAUDE.md file", i.e. the same loading pipeline.

Consequence for editing: anything that must hold **regardless** belongs in
`etc/claude-code/managed-settings.json` (`deny`/`ask`/`sandbox`) or a
`PreToolUse` hook. The managed `CLAUDE.md` carries the reasoning and the
behavioural shaping. Never describe it as a boundary.

## Conventions to preserve when editing

- **`CLAUDE.md` is always loaded; the skill is not. Don't "deduplicate" a rule into the skill.** A rule that lives *only* in `global/skills/cannoncluster/` silently stops firing in sessions that don't look Cannon-shaped — commit `def7971` is the precedent, where the branch → PR default lived only in `references/git-on-cannon.md` and so missed the light-editing-then-commit session it matters most for. Overlap between `global/CLAUDE.md` and the skill is therefore often deliberate redundancy, not waste. Mechanics, recipes, and lookup URLs belong in the skill; rules whose failure is silent, delayed, or not cluster-shaped stay in whichever always-loaded tier owns them (managed for policy, `global/CLAUDE.md` for account mechanics).
- **Cite the source; don't re-explain it. Three exceptions.** Both always-loaded files are rationed context, so a rule is normally one imperative line plus the authoritative FASRC URL — the explanation is what the linked page is for. Keep rationale attached on exactly three rules, where the violation looks like a *sensible shortcut* and a bare imperative is easy to reason around: netscratch `touch`-to-dodge-purge (FASRC calls it filesystem abuse; this repo once shipped the opposite advice), treat-a-denial's-intent-as-binding (routing around a denial looks helpful), and the 1-minute Slurm-poll floor (a documented floor reads as a budget to spend down). Adding a fourth needs the same test, not a general sense that context would help.
- **Security rules and approval gates are load-bearing, not boilerplate — and each prose section maps to its own permissions array, in its own tier.** `permissions` has three arrays, evaluated `deny` → `ask` → `allow` (first match wins). Since the managed/user split, the prose↔array mapping spans two tiers and both halves must be kept:
  - **Managed tier**: `etc/claude-code/CLAUDE.md`'s `## Permissions` section ↔ `etc/claude-code/managed-settings.json`'s `deny` array. **The managed tier is deny-only and gates nothing**, and that absence is load-bearing: an `ask` rule is not auto-approved by any permission mode, a non-interactive run denies anything that would prompt, and managed settings are unoverridable — so a managed `ask` entry is a capability no scripted agent on the cluster could ever use. Don't re-add the key. Every `deny` entry must additionally pass **"does FASRC restrict this for a human user?"** — if an ordinary unprivileged account may do it, an agent may too, and a managed rule forbidding it is this repo inventing policy FASRC doesn't have. Exactly one entry is exempt and labelled as such (`Bash(nmap *)`, administrator judgement); a second unsourced entry is a defect. Deny is absolute — an allow rule cannot carve an exception out of it — so only put things there that should never happen.
  - **User tier**: `global/CLAUDE.md`'s `## This account's own gates` ↔ the entries in `global/settings.json` that `managed-settings.json` deliberately omits as workflow preference — package installs, `git push` to `main`/`master` or force-push, and the `~/.git-credentials` helper rule. This section exists *only* for entries managed doesn't cover; anything managed already states must not reappear here.
  - A gate means "prompt me" and belongs in **`ask`**, never `deny` — filing it under `deny` turns it into "never, even if I say yes". `ask` also prompts every time even when a narrower `allow` matches, so a gate can't be silently retired by one "don't ask again".
  - Routine, obviously-safe operations → **`allow`**. Note `allow` is user-tier only: a managed `allow` would be equally unoverridable and would make things worse, which is why `managed-settings.json` has no `allow` array.

  If you change one side, update the other — and check you changed it in the right tier. Two things that make this mapping subtler than it looks, both worth preserving:
  - **Some gates belong in `deny` because approving them is meaningless on an unprivileged account.** `sudo`, `dnf`/`yum`/`rpm` need root, which this account will never have, so there is nothing a prompt could usefully ask. Don't "fix" them into `ask` for symmetry with the prose.
  - **A Bash rule matches the command text Claude writes, so it is not a security boundary around a program.** `Bash(curl *)` misses `/usr/bin/curl` and `sh -c 'curl …'`; `Bash(rm -rf *)` and `Bash(git push *main*)` have the same limit plus their own evasions (e.g. `git push` with no args resolving to main via upstream tracking) — see the `ask`/`sandbox`/`hooks` entries in `global/settings.json` for what's covered and `global/hooks/git-push-main-check.sh` for the one case that needs runtime state instead of a glob. Real filesystem/network enforcement is sandboxing; to inspect full command text with your own logic, use a `PreToolUse` hook. Don't describe these rules as if they were airtight.
- **FASSE vs. Cannon separation is a hard rule, repeated deliberately** in `global/CLAUDE.md` and the skill: FASSE is a physically separate Level-3 environment, and Level-3 data must never cross to Cannon or back. Don't collapse this into a single "cluster" concept when editing either file.
- **Don't state FASRC policy from memory.** `global/CLAUDE.md` has a section specifically warning against asserting quota/retention/security policy without checking the current `docs.rc.fas.harvard.edu/kb/policy-*` page — this repo previously shipped a netscratch `touch`-to-dodge-purge suggestion that turned out to violate actual FASRC policy. Any new guidance about cluster policy added here should link to the authoritative docs rather than assert the rule directly.
- **Placeholders are intentional — but only in files meant to vary per account/project.** Angle-bracket tokens (`<your_lab>`, `<lab_group>`, `<ENV>`, `<PATH>`) and `> Template for...` blockquote instructions in `global/account.md`, `per-project/CLAUDE.md`, `global/settings.local.json`, and `per-project/settings.json` mark first-run discovery steps meant to be resolved once and written back with concrete values — don't "fix" them by inventing generic defaults that apply to no one. `global/CLAUDE.md`, `global/settings.json`, and both files under `etc/claude-code/` are the exception: all are deliberately placeholder-free. The `global/` pair must stay identical across every unprivileged account; the `etc/claude-code/` pair must stay identical across every *node*, since one deployed copy serves all users — anything that would otherwise need a placeholder belongs in `global/account.md` (for `CLAUDE.md` facts) or `global/settings.local.json` (for permission entries) instead.
