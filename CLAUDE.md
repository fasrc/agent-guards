# CLAUDE.md

Guidance for Claude Code working in this repository.

## What this repository is
`agent-guards` is **not a software project** — no build/packaging/test
tooling, none to be invented. It's governance/guardrail templates
controlling Claude Code's behavior for FAS RC users (Cannon, FASSE where
noted): Markdown/JSON/shell files copied or symlinked into `~/.claude/` or a
project repo root, not code that runs on its own.

**Carve-out:** validating the templates — internally consistent, correctly
anchored, placed where Claude Code reads them — is in scope; building/
packaging/testing them as software is not. This validation has caught real
defects only by careful reading: relative-anchored `Read(.env)` denies
(#36), `allowManagedPermissionRulesOnly` voiding the user permission tier
(#68), `disableBypassPermissionsMode` at a schema-ignored key (#69).
`docs/managed-deployment-proposal.md` commits to CI validation before any
managed rollout.

Write for a *future Claude Code session reading these files as its own
instructions*, not a documentation reader: concrete, imperative, unambiguous.

## Structure
- `etc/claude-code/` — **managed (org) tier**, mirrors real
  `/etc/claude-code/`; FASRC-staff deployed, not user-copied.
  `CLAUDE.md` is the policy floor, loads first, can't be excluded, no
  `@`-imports. `managed-settings.json` is the actual enforcement boundary
  (`deny`/`ask`, `disableBypassPermissionsMode`, telemetry,
  `deniedMcpServers`) and deliberately duplicates the user tier.
- `global/` — **account-wide**, lands in `~/.claude/`. `CLAUDE.md`: identical
  per account, **no** FASRC policy (restating it is the double-documentation
  failure this split prevents) — job mechanics, git branch→PR default,
  env/shell hygiene, the gates managed omits, credential-helper rule,
  workspace hygiene. `account.md`: template for `~/.claude/account.md`,
  first-run discovery (identity, FASSE, partition, storage, env-manager),
  never copied back into the template. `settings.json`: baseline + universal
  `allow`/`ask`/`deny`, no placeholders. `settings.local.json`: only entries
  that vary per account. `skills/cannoncluster/`: mechanics, loaded on demand.
- `per-project/` — a **project's own repo**: `CLAUDE.md` (build/test/lint,
  entry points, data, containers), `settings.json` (checked-in tooling perms).

## The four-layer model
**Managed → Universal → Account → Project**, for both `CLAUDE.md` and
`settings.json`. Preserve this layering on every edit. Managed
(`etc/claude-code/`): FASRC policy, loads first, can't be excluded — nothing
below may restate it ("one rule, one tier"). Universal (`global/CLAUDE.md`,
`settings.json`, the skill): account standard, identical across accounts,
assumes Managed is present. Account (`account.md`, `settings.local.json`):
facts/permissions that genuinely vary per account, resolved once. Project
(`per-project/*`): must follow, never contradict, Universal; state a genuine
exception explicitly — a *stricter* project rule isn't a contradiction, only
one that *loosens* a global restriction is. Reconcile divergences in
`global/`, never let per-project copies drift.

### One rule, one tier
Both managed and `~/.claude/CLAUDE.md` load every session — a rule in both
is pure context cost and a second place to drift. **If managed states it, no
lower tier restates it.** New rule → FASRC policy (→ managed) or account
mechanics/preference (→ `global/`)? Prefer managed when ambiguous. Opposite
of the skill rule below: the skill is *conditionally* loaded (duplication
buys delivery); managed is *unconditional* (duplication buys nothing).
Mitigation: `account.md`'s **Managed tier present** field — if `no`, say the
policy tier is absent rather than proceed as if loaded.

### Settings mirror, instructions don't; guidance not enforcement
"One rule, one tier" governs `CLAUDE.md` only — settings never enter
context, so duplication is free and merge semantics make it safer (list
keys combine, lock keys take the strictest). Invariant: **managed ⊆ user**
— every `managed-settings.json` entry also appears in `global/settings.json`;
user additionally carries preference entries and the whole `allow` array.
Read a managed-only key's full reference before activating it — inert at
user tier ≠ correct once promoted (`allowManagedMcpServersOnly` looked like
a narrow allowlist but locked to an undefined key and suppressed
`deniedMcpServers` everywhere; removed, not promoted).

Per Anthropic, *"Settings rules are enforced by the client regardless of
what Claude decides to do. CLAUDE.md instructions shape Claude's behavior
but are not a hard enforcement layer."* A user `CLAUDE.md` can contradict
managed; a session with CLAUDE.md off drops managed too. Anything that must
hold regardless belongs in `managed-settings.json` or a `PreToolUse` hook —
never describe managed `CLAUDE.md` as a boundary.

## Conventions to preserve
- **`CLAUDE.md` always loads; the skill doesn't.** Don't move a rule into
  the skill to deduplicate — precedent `def7971`, branch→PR default missed
  because it lived only in `references/git-on-cannon.md`. Mechanics/URLs →
  skill; rules whose failure is silent or not cluster-shaped → the owning
  always-loaded tier.
- **Cite the source; don't re-explain — three exceptions only**: netscratch
  `touch`-to-dodge-purge, treat-a-denial-as-binding, the 1-minute Slurm-poll
  floor (each looks like a sensible shortcut). A fourth needs the same test.
- **Security rules/gates map prose → permissions array, in its own tier**
  (`deny`→`ask`→`allow`, first match wins). Managed `CLAUDE.md`
  "Permissions" ↔ `managed-settings.json` `deny`, **deny-only** (a managed
  `ask` is unusable non-interactively) — every entry must pass "does FASRC
  restrict this for a human?", `Bash(nmap *)` is the one labelled exception.
  User `global/CLAUDE.md` "This account's own gates" ↔ `global/settings.json`
  preference entries managed omits (installs, push-to-main/force,
  credential-helper). Gate = "prompt me" → `ask`, never `deny`; some gates
  belong in `deny` anyway because approving is meaningless (`sudo` needs
  root). A Bash rule matches command text, not program identity — real
  enforcement is sandboxing/hooks, not the glob. Change one side → update
  the other, in the matching tier.
- **FASSE/Cannon separation is a hard rule, repeated deliberately** in
  `global/CLAUDE.md` and the skill — don't collapse into one "cluster" concept.
- **Don't state FASRC policy from memory** — link the current
  `docs.rc.fas.harvard.edu/kb/policy-*` page (precedent: a shipped
  netscratch-purge suggestion that violated actual policy).
- **Placeholders are intentional, only where files vary per account/
  project**: `account.md`, `per-project/*`, `settings.local.json`. Don't
  "fix" with generic defaults — `global/CLAUDE.md`, `global/settings.json`,
  and `etc/claude-code/*` are placeholder-free by design, identical across
  every account/node.
