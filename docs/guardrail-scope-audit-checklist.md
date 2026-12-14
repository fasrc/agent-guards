# Guardrail scope-audit checklist

**Status:** living checklist — re-run it, don't just read it once.

## Purpose

`agent-guards`' guardrails only do their job if they are, for every
unprivileged FASRC Cannon/FASSE account:

1. **Correct** — matches how Claude Code actually evaluates settings.
2. **Accurate** — matches current FASRC cluster policy, not a snapshot of it.
3. **Applicable** — true for every unprivileged account, not just the one
   that happened to write the rule.
4. **Non-bottleneck** — doesn't gate routine, already-safe operations.

There is no automated tooling for checking any of this **today**, but there
should be: root `CLAUDE.md`'s "not a software project" rule carves out
validation of the templates themselves, and
[`managed-deployment-proposal.md`](managed-deployment-proposal.md) commits to
having it in CI before asking FASRC staff to deploy anything. Until that
exists, this checklist is the mechanism, and the items below marked with a
runnable snippet are the ones most ready to be lifted into it.

**Treat the manual process as known-insufficient, not as the goal.** Drift
between deployed `~/.claude/*` files and this repo's templates has already
happened silently four separate times. Worse, three substantive defects
shipped and were caught by a person reading carefully rather than by this
checklist: a permission glob with a relative instead of an anchored path
(PR #36, caught in a proposal-doc review), `allowManagedPermissionRulesOnly`
silently voiding every user-tier `allow`/`ask`/`deny` rule (PR #68), and
`disableBypassPermissionsMode` placed at a top level where the published
schema ignores it without error (PR #69, caught by an outside contributor).
This checklist exists so the next gap is caught by a process instead of by
chance — and its own track record is the argument for automating the parts
that can be automated.

**How to use this**: run each scope section below in order. For every item,
re-fetch the cited external reference — don't trust a previous cycle's "still
accurate" note to still hold. Produce a *dispositioned* finding for each
issue found (keep / tighten / loosen / escalate), not a pass/fail. Append
dated findings to the log at the bottom of this file rather than writing a
separate report each cycle.

**Run this**: whenever `global/settings.json` or `global/CLAUDE.md` changes,
after any FASRC infrastructure announcement (new partitions, storage-tier
changes), and at least quarterly regardless of edits, to catch drift in the
external docs this repo depends on but doesn't control.

## Terminology note

This repo's own vocabulary ("Universal" / "Account" / "Project" layers, see
root `CLAUDE.md`) doesn't map 1:1 onto Claude Code's real settings hierarchy
(managed > CLI args > project-local personal > project shared > user). In
particular: `global/account.md` and `global/settings.local.json` — what this
repo calls the "Account" layer — both deploy under `~/.claude/`, which makes
them part of Claude Code's **user** scope, not a project-local one, despite
the `settings.local.json` filename. Scope 2 below covers both halves of the
user scope together for that reason.

There is also a real, unfilled scope: Claude Code's actual project-local
*personal* settings (a gitignored `<repo>/.claude/settings.local.json`).
Nothing in this repo templates it. See scope 4.

---

## 1. Managed policy

*Authored for deployment to `/etc/claude-code/` on Cannon and FASSE. Check
whether it is actually deployed on the node you're auditing from
(`ls /etc/claude-code/CLAUDE.md`) before interpreting anything below —
"deployed" and "in the repo" are different states and the gap between them
is itself a finding.*

**Files**: [`etc/claude-code/CLAUDE.md`](../etc/claude-code/CLAUDE.md),
[`etc/claude-code/managed-settings.json`](../etc/claude-code/managed-settings.json),
[`docs/managed-deployment-proposal.md`](managed-deployment-proposal.md). The
managed-only keys that would be inert if they appeared in `global/settings.json`
(`allowManagedMcpServersOnly`, `allowManagedPermissionRulesOnly`,
`allowManagedHooksOnly`, `sandbox.filesystem.allowManagedReadPathsOnly`,
`sandbox.network.allowManagedDomainsOnly`) — none should be there now;
`allowManagedMcpServersOnly` was removed rather than promoted, and the others
have never been set.

**External references**: `https://code.claude.com/docs/en/managed-settings`
(managed-only key list, `managedSourcesBehavior`),
`https://code.claude.com/docs/en/settings` (precedence order),
`https://code.claude.com/docs/en/memory` (managed CLAUDE.md location,
`claudeMdExcludes` exemption, `claudeMd` key, the **Project instructions**
values); plus every `docs.rc.fas.harvard.edu` policy page cited inline in
`etc/claude-code/CLAUDE.md`. No FASRC `kb/policy-*` page documents this
harness itself — don't invent a URL for it.

**Checklist**:
- **Run this first: _does FASRC restrict this for a human user?_** For every
  entry in `managed-settings.json`, name the page that restricts the behaviour
  for an ordinary unprivileged account. If there isn't one, the entry is this
  repo inventing policy FASRC doesn't have — made unoverridable and (for `ask`)
  un-automatable cluster-wide. Two entries failed this in the 2026-11-19 cycle,
  both written from memory in the same sitting that produced the rule against
  doing so, so treat it as a *verification* step with sources in hand, not a
  recollection step. Exactly one entry is allowed to have no page behind it —
  `Bash(nmap *)`, labelled administrator judgement in `etc/claude-code/README.md`.
  Any second such entry is a finding.
- **No `ask` array in `managed-settings.json`.** Its absence is load-bearing,
  not an omission: `ask` beats every permission mode including
  `bypassPermissions`, `-p` denies anything that would prompt, and managed is
  unoverridable — so any entry there is permanently un-automatable cluster-wide.
  A re-added `ask` key is a finding regardless of what's in it.
- **`managed-settings.d/` holds no `*.json` fragment**, or if it does, that
  fragment's entries pass the same source test and *add* only (a drop-in cannot
  relax a base rule). Check both files parse — a malformed one stops Claude Code
  starting fleet-wide.
- **Standalone test.** Read `etc/claude-code/CLAUDE.md` *alone* and ask whether
  an agent with no `~/.claude/` at all would behave acceptably — on Cannon and
  on FASSE. That is the real deployment condition for most users, and it is the
  single most important item in this scope.
- **One rule, one tier.** No rule appears in both `etc/claude-code/CLAUDE.md`
  and `global/CLAUDE.md`. Both are always loaded, so overlap is a defect, not
  redundancy. Read them side by side; any sentence that could sit in either is
  a finding.
- **Nothing was lost in the split.** Every rule deleted from `global/CLAUDE.md`
  has an equivalent in the managed file, and the three deliberately user-tier
  entries (package install, `git push` target, credential helper) are *not* in
  managed.
- The managed file still carries no `@`-imports and no placeholders — one
  deployed copy serves every user on the node.
- `global/account.md`'s `Managed tier present` bullet still exists and the
  `account-setup` skill still resolves it. This is the only thing standing
  between a missed config-management run and a session with no policy tier.
- Every FASRC quote in the managed file still appears verbatim at its source.
- The proposal's quoted `deny`/`ask` arrays still match
  `etc/claude-code/managed-settings.json` and `global/settings.json`.
- The proposal's "currently inert" key list still matches Anthropic's current
  managed-only key list.
- The proposal's scope statement hasn't been outdated by a new node class.

**Drift detection**: if a managed tier is deployed, diff the deployed
`/etc/claude-code/*` against this repo's `etc/claude-code/*` — byte-identical
expected, no placeholders to account for. If it isn't deployed, that is the
finding: `global/CLAUDE.md` assumes it and no longer carries policy itself.
Also diff the proposal's quoted arrays against the live JSON.

Two failure modes that a diff cannot see, both fleet-wide, both to check on
the node itself:
- **`ls -l /etc/claude-code/managed-settings.json` must show `-rw-r--r-- root
  root`.** A file the OS won't let a user read **fails open, silently** —
  "every session starts without that source's policies." The policy looks
  deployed and is not in force. This is the most dangerous way to get the
  deployment wrong.
- **`/status` must name the source** — `Enterprise managed settings (file)`,
  or `(file + drop-ins)` where a fragment exists. `claude doctor` names the
  source and key when a managed value isn't the one in force.

---

## 2. User instructions

Covers `global/CLAUDE.md`, `global/settings.json`,
`global/skills/cannoncluster/**`, `global/hooks/*`, `global/account.md`, and
`global/settings.local.json` — all of which deploy under `~/.claude/`.

**Files + deployed counterparts**: `~/.claude/{CLAUDE.md, settings.json,
account.md, settings.local.json, hooks/*, skills/cannoncluster/**}` on the
auditor's own account.

**External references**: `https://code.claude.com/docs/en/permissions`,
`https://code.claude.com/docs/en/settings`,
`https://code.claude.com/docs/en/memory` (CLAUDE.md `@`-import semantics),
`https://code.claude.com/docs/en/hooks`; plus every
`docs.rc.fas.harvard.edu/kb/policy-*`, `kb/running-jobs`, `kb/fasse`, and
`kb/ai-agents` page cited inline in `global/CLAUDE.md` and in
`global/skills/cannoncluster/references/*.md`.

**Checklist**, mapped onto the prose-to-permissions-array convention from
root `CLAUDE.md`:

- **Deny prose ↔ `deny`**: every deny glob is anchored (`//**/` or `~/`,
  never bare/relative — this is the exact bug class the managed-deployment
  proposal documents as previously shipped); no deny glob broad enough to
  false-positive on a legitimate non-secret file. **Note the prose half now
  lives in `etc/claude-code/CLAUDE.md`'s "Permissions" section, not in
  `global/CLAUDE.md`** — check the mapping across tiers, and treat any
  reappearance of deny prose in `global/CLAUDE.md` as a one-rule-one-tier
  violation.
- **Gate prose ↔ `ask`**: every gate is genuinely hard-to-reverse or
  affects shared/external state — not merely "looks risky"; the array
  matches the prose exactly, including the documented evasions (bare
  `git push` resolving to main via upstream tracking, `sh -c 'curl ...'`
  bypassing a `curl *` glob). `global/CLAUDE.md`'s "This account's own gates"
  must contain *only* the entries `managed-settings.json` omits — package
  installs, the `git push` target, the credential-helper rule. The two git hooks
  (`git-commit-on-main.sh`, `git-push-main-check.sh`) are still wired into
  the deployed `~/.claude/settings.json`'s `hooks` key — the one thing a
  naive `cp`-style deploy silently drops.
- **Routine ops ↔ `allow`**: every entry is safe regardless of account, not
  just "hasn't caused a problem yet"; cross-check every "safe to run without
  confirmation" claim in `global/skills/cannoncluster/references/*.md`
  against the `allow` array — a documented-safe operation that still prompts
  is avoidable friction, not a security feature. (Exception: SLURM-controller
  commands like `scontrol`/`squeue`/`sinfo` stay gated even though they're
  read-only and unprivileged-executable — the prompt there is a rate-limit
  checkpoint, not friction to remove.)
- **Key placement ↔ "does it actually do anything?"**: every key sits where
  Claude Code reads it. This is its own check because **neither JSON parsing
  nor schema validation catches a misplacement** — the published schema sets
  `additionalProperties: true` at the top level (and `false` only inside
  `permissions`), so a key put at the top level that belongs nested, or one
  that's simply misspelled, validates cleanly and is silently ignored.
  `disableBypassPermissionsMode` shipped at the top level of
  `etc/claude-code/managed-settings.json` this way until PR #69; it belongs
  at `permissions.disableBypassPermissionsMode`. To check, compare each
  file's top-level keys against the schema's declared top-level properties
  and treat anything unrecognised as suspect, not as a harmless extra:
  ```bash
  curl -sL https://json.schemastore.org/claude-code-settings.json -o /tmp/cc-schema.json
  python3 -c "
  import json,sys
  ok=set(json.load(open('/tmp/cc-schema.json'))['properties'])
  for f in sys.argv[1:]:
      extra=set(json.load(open(f)))-ok
      print(f, '->', sorted(extra) or 'all top-level keys recognised')
  " global/settings.json global/settings.local.json per-project/settings.json etc/claude-code/managed-settings.json
  ```
  Pair this with the managed-only keys noted above: a key can be both
  correctly *placed* and still inert because it only functions at a tier
  this file isn't deployed to. Placement and tier are separate failure modes;
  check both. **And a third: whether the key does what its name suggests.**
  `allowManagedMcpServersOnly` is the standing example — it was inert in
  `global/settings.json`, and the obvious fix (promote it to managed) would
  have locked MCP to a `managedMcpServers` list this repo never defined,
  blocking every MCP server cluster-wide *and* disabling the user-tier
  `deniedMcpServers` entries sitting beside it. It was removed instead. Read
  a managed-only key's full reference entry before activating it; "inert"
  is not the same as "would be correct if active".
- **Account sub-layer** (`account.md` / `settings.local.json`): every
  placeholder is a genuinely per-account fact, not a universal default that
  snuck in (or vice versa); re-run the actual discovery commands (`whoami`,
  `id -Gn $USER`, `spart`) to catch staleness rather than trusting a prior
  resolution; `settings.local.json` contains only the `<your_lab>`
  substitution — any hand-added entry here is itself a scope violation.

**Drift detection**:
- `diff ~/.claude/CLAUDE.md global/CLAUDE.md` — expect byte-identical except
  the one documented bootstrap line about `@~/.claude/account.md` resolving
  to nothing.
- For `settings.json`, don't diff the whole file (Claude Code itself writes
  extra top-level keys like `enabledPlugins`/`effortLevel` that legitimately
  vary). Extract just the governance-relevant subtree from both files first:
  `jq '{env,permissions,hooks,sandbox,allowedMcpServers,deniedMcpServers}'`
  applied to the deployed file and the template, then diff the two extracted
  blobs.
- **Managed/user settings are mirrors, not exclusive tiers.** Unlike the two
  `CLAUDE.md` files, settings never enter context, so duplication costs nothing
  at runtime and buys defence-in-depth on a node that missed the deploy. Assert
  the *subset* relationship rather than equality: managed `deny` ⊆ user `deny`,
  managed `ask` ⊆ user `ask`, and managed `env`/`deniedMcpServers` ⊆ their user
  counterparts. A managed entry absent from the user tier is the finding.
  ```bash
  python3 -c "
  import json
  m=json.load(open('etc/claude-code/managed-settings.json'))
  g=json.load(open('global/settings.json'))
  for k in ('deny','ask'):
      extra=set(m['permissions'].get(k,[]))-set(g['permissions'].get(k,[]))
      print(k, '->', sorted(extra) or 'managed is a subset of user: OK')
  "
  ```
- `diff -r ~/.claude/skills/cannoncluster/ global/skills/cannoncluster/` — no
  placeholders live here, so any diff at all is drift.
- `diff ~/.claude/hooks/<name>.sh global/hooks/<name>.sh` for each hook —
  byte-identical expected.
- For `account.md`, diff section headings only
  (`diff <(grep '^#' global/account.md) <(grep '^#' ~/.claude/account.md)`)
  — content is expected to differ (placeholders resolved), but the section
  structure should track the template; a mismatch means a template update
  didn't propagate.

---

## 3. Project instructions

Covers `per-project/CLAUDE.md` and `per-project/settings.json` — the shared,
checked-in project layer.

**Files**: the templates; deployed counterpart is whatever real project repo
instantiates them as `<repo>/CLAUDE.md` and `<repo>/.claude/settings.json`.

**External references**: none beyond scope 2's Claude Code docs (project
scope load/merge behavior) — the template is designed to defer to the
universal layer rather than restate cluster policy itself.

**Checklist**:
- Any stated exception to universal guidance is explicit (per the template's
  own "Follows global guidance" section), never a silent divergence.
- The illustrative `Bash(pytest *)` entry has actually been swapped for the
  real project's test/build/lint invocation — a leftover unmodified entry in
  a non-Python project is a stale-template signal.
- No double-gating (re-adding `ask` friction the universal layer already
  clears) and no silent loosening (allowing something universal denies or
  asks).

**Drift detection**: structural diff only (section/heading list) between the
templates and a real instantiation — content is expected to vary per
project; the scaffold shouldn't silently fall behind template updates.

---

## 4. Local instructions — the gap

There is **no template anywhere in this repo** for Claude Code's actual
project-local personal scope: a gitignored `<repo>/.claude/settings.local.json`
for a single user's own overrides to a specific project, distinct from both
the account-wide `global/settings.local.json` and the shared, checked-in
`per-project/settings.json`.

This is confirmed intentional-by-omission for now — not a thing to close
silently while running this checklist.

**Checklist** (detection, not file review, since there's no file to review):
- Re-confirm root `CLAUDE.md` and `README.md` still accurately describe only
  the three files that exist, and don't imply coverage of this scope that
  isn't there.
- Watch for evidence that users are hand-writing personal project-local
  settings that *should* live in `global/settings.local.json` (account-wide)
  or `per-project/settings.json` (shared project) instead, because no
  sanctioned home exists for the personal-project case.

**Do not build a template to close this gap as a side effect of running this
checklist.** If real workaround behavior turns up, escalate it as a separate
repo-design discussion/PR — this checklist only detects and reports the
signal.

---

## Findings log

<!-- Append dated entries below, newest first. Format: `### YYYY-MM-DD` then
a short dispositioned list (keep / tighten / loosen / escalate) per scope
touched. -->

### 2026-11-19 (managed tier re-scoped around cluster facts)

Trigger: design a managed `managed-settings.json` that is non-blocking for
agentic workflows while still carrying cluster policy. Scopes 1 and 2.

**New standing test for scope 1, and it should be run before any other item
there: _does FASRC restrict this for a human user?_** If an ordinary
unprivileged account may do something freely, an agent may too — and a managed
rule forbidding it is this repo inventing policy FASRC does not have, made
unoverridable and un-automatable cluster-wide. This replaces the weaker "facts
vs. mechanics" framing because it is checkable against a document rather than
against judgement.

**It caught two defects in this cycle's own first draft**, both asserted from
memory with no source, both by the author of the rule that forbids exactly
that:
- An `AUP` grouping denying `nc`/`nmap`/`telnet`/`ftp`/`sshpass`.
  `kb/acceptable-use` does not mention scanning, probing, penetration testing,
  credential tools, or network services **at all**. The `ftp` entry alone would
  have made anonymous FTP to NCBI — routine bioinformatics on Cannon —
  impossible cluster-wide.
- `Bash(touch *holyscratch*)`. `holyscratch` appears nowhere in this repo and
  `/n/holyscratch01` does not exist on the node. Invented from recollection of
  older FASRC scratch naming.

Both removed. **The finding is the pattern, not the two entries**: "don't state
FASRC policy from memory" has now failed twice in a row at the point of
*writing new rules*, not of repeating old ones. Scope 1 gains a check that
every `deny` entry names its source, intended as a CI assertion against an
explicit source map rather than a reviewer's attention.

**Managed `ask` emptied entirely — _loosen_, and the headline change.** Research
from the previous entry established that `ask` beats every permission mode
including `bypassPermissions`, and that `-p` denies anything needing approval.
Composed with managed being unoverridable: every entry in managed `ask` was a
capability no scripted agent on Cannon or FASSE could ever use. The array held
32 entries including `curl`, `wget`, `rsync`, and `apptainer exec`. The key is
now absent. Everything in it moved to the user tier, where the affected person
can lift it. Reinforcing fact: `--bare` skips CLAUDE.md, so for scripted runs
`managed-settings.json` is the *only* policy carrier that arrives.

**Managed `deny` re-grounded on three sources** — privileges the account lacks;
`kb/ai-agents`' DUA clause (the one published rule that restricts an agent more
than a human, and so the only basis for credential denies at machine scope);
and one explicitly-labelled administrator-judgement entry, `Bash(nmap *)`,
retained at the deploying admin's direction with no citable page.

**`~/.ssh` blanket deny removed — _loosen_, correctly.**
`kb/ssh-to-a-compute-node` makes SSH to one's own running job a sanctioned
monitoring workflow and requires a keypair plus an `authorized_keys` entry, so
an agent helping with that setup must be able to see whether they exist.
`Read(//**/.ssh/**)` blocked all of it, and `Read(//**/id_rsa*)` blocked
`id_rsa.pub` through its trailing `*`. Now private-key names without the
wildcard, in both tiers, plus a `sandbox.filesystem.allowRead` carve-out for
`authorized_keys`/`config`/`known_hosts` so the OS-level layer agrees with the
permission layer. Residual: a private key with a non-standard name and no
`.pem`/`.key` extension is readable.

**`.secrets/**` gap found and closed — _tighten_.** A file such as
`~/.secrets/local.env` matched **none** of `//**/.env` (needs a file named
exactly `.env`), `//**/*secret*` (matches a trailing path segment; the segment
is `local.env`), or `//**/secrets/**` (matches a directory named `secrets`, not
`.secrets`). The dotted form — the more natural choice for a dotfile directory
— got *less* protection than the undotted one. Added to both tiers.

**Correction, same cycle:** the first version of this entry justified the
addition by claiming `~/.secrets/local.env` is "the path this repo's own
documented PAT workflow uses". It is not. The documented store is
`~/.gh-pat-store/local.env`
(`global/skills/cannoncluster/references/claude-code-github-pat-setup.md`), and
it is named that way *deliberately* so that the narrowly-carved
`Bash(grep * ~/.gh-pat-store/*)` allow can survive the `Read(//**/*secret*)`
deny. The glob gap is real and the entries stay; the stated reason for them was
wrong. **That is a third instance of the same defect this entry is otherwise
about** — writing a justification from recollection instead of from the file —
and it was caught by a reviewer, not by the author or this checklist. It
strengthens rather than weakens the case for making "every `deny` entry names
its source" a mechanical CI assertion: the source map would have had to point
at a real file, and this one didn't exist.

**Slurm poll-cadence globs removed from managed — _loosen_, dispositioned.**
The 15 `while`/`until`/`for` entries caught the literal loop form and nothing
else (`watch squeue`, sleep-separated calls, wrapper scripts, repetition across
turns). Counting call frequency needs state no glob has. `etc/claude-code/CLAUDE.md`'s
cadence section is now the sole carrier; the named successor is a root-owned
`/etc/claude-code/hooks/`. **User-tier copies retained** — no cost there and
not cluster-wide blocking. Do not read the managed absence as an oversight next
cycle.

**`CLAUDE_CODE_SUBPROCESS_ENV_SCRUB` removed from _both_ `env` blocks.** It
appears in neither `code.claude.com/docs/en/settings-reference` nor
`.../env-vars`. Shipping an undocumented key that alters subprocess
environments, cluster-wide, on a system where every action is a subprocess and
automation passes credentials through the environment, is not defensible. Its
presence was itself a small instance of the same pattern as the two defects
above: adopted because it sounded protective, never checked. Removed from the
user tier as well, not just managed — leaving it there would have contradicted
the automation pattern this same cycle documents (export a variable in the job
script, let the shell expand it) by silently defeating the mechanism it relies
on.

**Also corrected**: `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` does more than
the settings reference's summary implies — per the env-vars page it disables
auto-updates, telemetry, error reporting, `/feedback`, release notes, PR badge
checks, and feature-flag fetching, **which makes Remote Control unavailable**.
It therefore subsumes `DISABLE_TELEMETRY`/`DISABLE_ERROR_REPORTING`. Kept all
three for explicitness; flagged for the deployer to decide.

**`kubectl`/`terraform`/`cdk` removed from both tiers** — not FASRC
infrastructure, inherited from a generic devops config.

**New structure**: `etc/claude-code/managed-settings.d/`, for the one axis where
Cannon and FASSE genuinely differ. Verified merge semantics: base merges first,
then `*.json` alphabetically; lists "combine, with duplicates removed"; base and
drop-ins are a single managed source, so `managedSourcesBehavior` is irrelevant.
A fragment can therefore only *add* restrictions. **Ships with no fragment** —
the FASSE slot is deliberately unfilled pending FASRC data governance, because
drafting Level-3 egress rules from memory is the defect this entry already
records twice.

**Two fleet-wide deployment facts added to scope 1's drift detection**, both
verified and neither previously recorded: a managed file the OS won't let a user
read **fails open, in silence** ("every session starts without that source's
policies"), so `0600` is the most dangerous way to get this wrong because the
policy looks deployed; and a **malformed** base or drop-in file stops Claude
Code from starting, "even when another admin source delivers a valid policy."
The second converts the CI-validation commitment in the proposal from good
practice into an outage guard. Verify with `/status`, which reports `(file)`,
`(drop-ins)`, or `(file + drop-ins)`.

**Open, flagged to the deployer**: whether managed `DISABLE_TELEMETRY=1`
suppresses FASRC's *own* OpenTelemetry export (the monitoring page and the
settings reference disagree, and managed `env` can't be unset by a user —
getting it wrong pins the fleet blind); whether auto-updates-off is wanted;
`nmap`'s basis; and the two standing tests (`--bare` and `allowedMcpServers: []`).

### 2026-11-18 (second entry — settings tiers)

Trigger: request to apply the managed/user `CLAUDE.md` split to the settings
files too. Scope 1 and scope 2.

**The request was partly declined, with reasons.** Measured first: the `deny`
arrays are *identical* (69/69) and the `ask` arrays are already correctly split
(managed 32 is an exact subset of user 48; the 16 extras are package installs and
the `git push` target). So the split already existed. The duplicated `deny` was
left in place deliberately — the "one rule, one tier" rationale is **context
cost**, and settings never enter context. Duplication is free at runtime and
strictly safer given list-merge semantics. Codified as a new convention in root
`CLAUDE.md`: *settings mirror, instructions don't*, with **managed ⊆ user** as
the invariant to check instead of equality. A runnable subset check is now in
scope 2's drift-detection list.

**A worse defect than the one originally flagged.** `global/settings.json` set
`allowManagedMcpServersOnly: true`, long documented here as a known-inert
managed-only key awaiting a managed tier. The obvious move — promote it — would
have been wrong. Per its reference entry it locks MCP to the **`managedMcpServers`**
list, a *different* key this repo has never defined, and it makes Claude Code
**ignore `deniedMcpServers` in user, project, and local settings**. Activating it
would have left no MCP servers available on Cannon or FASSE while simultaneously
disabling the three denies it sat beside. Removed rather than promoted.
`deniedMcpServers` and the `env` telemetry pins were mirrored into managed
instead, both of which genuinely work at that tier.

**Third failure mode added to the key-placement check**: beyond *is it placed
right* and *is it at a tier that reads it*, ask **does it do what its name
suggests**. Read a managed-only key's full reference entry before activating it.

**Open, flagged to the deployer, not resolved here**: `global/settings.json` still
sets `"allowedMcpServers": []`. The documented default is "unset, so every MCP
server is available," and the docs never say what an explicit empty array does. If
`[]` reads as "allowlist of nothing," the user-tier file already blocks every MCP
server — which contradicts the posture chosen this round and would make
`deniedMcpServers` redundant. Left unchanged rather than altered on a guess;
recorded as an open question in the proposal.

**Also open, from the same research**: `ask` rules are denied in non-interactive
runs and **no permission mode overrides them, including `bypassPermissions`**.
Combined with managed settings being unoverridable, every entry in managed `ask`
is permanently un-automatable cluster-wide. Re-scoping that array is its own
cycle. Related: `--bare` skips CLAUDE.md entirely (so the managed policy file is
not delivered to scripted runs) and is slated to become the default for `-p`.

### 2026-11-18

Trigger: FASRC staff confirmed the managed tier will actually be deployed, to
**both Cannon and FASSE**, as a separate `/etc/claude-code/CLAUDE.md`. Scopes 1
and 2 restructured.

**Architecture change — the repo is now four layers, not three.** Managed sits
above Universal. The design target moved from "`global/CLAUDE.md` is the only
file anyone loads" to "the managed file is the floor for every session,
including the majority of users who never create a `~/.claude/`". Consequences:
`etc/claude-code/CLAUDE.md` became complete and standalone FASRC policy;
`global/CLAUDE.md` became an account layer that restates none of it.

**New standing rule: one rule, one tier.** Both files are always loaded, so a
rule written into both is context paid by every user on every turn plus a second
place to drift. This is deliberately the *opposite* of the `CLAUDE.md`-vs-skill
convention — the skill is conditionally loaded, so duplicating into it buys
guaranteed delivery; the managed tier is unconditionally loaded, so duplicating
into it buys nothing.

**Sizing**: 226 lines (global, pre-change) + 132 (managed) = 358 naive deployed.
Now 110 + 112 = 222 — 38% below naive, and slightly below what a user loads from
`global/CLAUDE.md` alone today. Verified zero section overlap and zero
sentence-level overlap by keyword sweep in both directions.

**Dependency introduced, mitigated not eliminated.** `global/CLAUDE.md` now
assumes the managed tier exists. A node that misses the config-management run
has no policy tier and a user file that assumes one. Mitigation: a new
`Managed tier present` bullet in `global/account.md`, resolved by the
`account-setup` skill; when it reads `no`, `global/CLAUDE.md` instructs Claude
to say policy is absent rather than proceed. Also recorded in
`etc/claude-code/README.md`: **deploy managed before publishing the slimmed
`global/`**, or early adopters sit in a window with neither tier carrying policy.

**Verified against Anthropic's docs, not assumed** (`code.claude.com/docs/en/memory`):
`/etc/claude-code/CLAUDE.md` is a real managed-policy location; it loads before
user and project files; `claudeMdExcludes` cannot exclude it; a session with
CLAUDE.md loading off drops it anyway. The `claudeMd` key was evaluated as a way
around that last point and **rejected** — its documented precedence is "same as
a managed CLAUDE.md file", i.e. the same loading pipeline, so it buys no
resilience while turning reviewable Markdown into an escaped JSON string. Worth
re-testing with root if anyone wants certainty.

**Rationale policy tightened**: a rule is now one imperative line plus its FASRC
URL, with rationale kept on exactly three where the violation looks like a
sensible shortcut — netscratch `touch`, treat-a-denial's-intent-as-binding, and
the 1-minute poll floor. Adding a fourth requires the same test.

**Open**: the managed `CLAUDE.md` is guidance, not enforcement, and this
restructure does not change that. The only way to enforce the cross-call Slurm
cadence is a root-owned `/etc/claude-code/hooks/` `PreToolUse` hook — now
feasible, since FASRC staff control the node image. Two unknowns to close first
(does a missing/non-executable hook fail open or closed; `disableAllHooks: true`
unloads managed hooks too). Escalate as its own cycle.

### 2026-11-16

Trigger: ad hoc review of `etc/claude-code/CLAUDE.md` against the scope
sentence in its own `README.md`. Scopes 1 and 2 touched.

**Scope 1 — managed policy: _tighten_.** The draft managed `CLAUDE.md` had
drifted from "not cluster mechanics … not a user's workflow preferences."
Removed three bullets that are job mechanics rather than enforceable FASRC
policy — `sbatch`-vs-backgrounded-`salloc`, "a job ID is not a running job,"
and "never guess an account's default partition or storage-tier paths." All
three already existed near-verbatim in `global/CLAUDE.md`, so the trim was
lossless. Replaced the per-partition-table "never guess resource limits"
bullet with a terse line grounded in `kb/responsibilities/` §§2 and 8.
Standing test for next cycle: of each bullet here, ask *would an FASRC
administrator enforce this, or is it advice about doing the user's job well?*

**Scope 2 — user instructions: _keep, plus an accuracy fix_.** Received the
removed mechanics (already present) and gained the remaining admin-level
rules from `kb/responsibilities/`: `sbatch` pacing (0.5–1 s), the 10,000-job
per-user cap, the ≥10-minute runtime request, the test-partition
prohibition, and the resource-misuse clause.

**Scope 1 + 2 — FASRC accuracy defect found: _escalate, now fixed_.** This is
the failure mode the "don't state FASRC policy from memory" rule exists to
catch, and it had shipped. Four files asserted the Slurm polling cadence as a
flat "never more than once per 10 minutes" **hard rule** with `sacct`
**exempt**. `https://docs.rc.fas.harvard.edu/kb/responsibilities/.md` §"Don't
bother the scheduler too frequently – Slurm Poll" actually says: *"Optimally,
one can poll Slurm using these commands once every 10 minutes or so with an
absolute cutoff at once every minute,"* and *"sacct … you can poll more
frequently with this method with a cadence of once per minute."* So 10
minutes is FASRC's recommendation, **1 minute is the hard floor**, and
`sacct` is outside the 10-minute cadence but **still capped at once per
minute** — not unlimited. Corrected in `etc/claude-code/CLAUDE.md`,
`global/CLAUDE.md`, `global/skills/cannoncluster/{SKILL.md,
references/gotchas.md}`, `README.md`, and
`docs/managed-deployment-proposal.md`, each now attributing the rule to FASRC
rather than stating it as this repo's own. `etc/claude-code/managed-settings.json`
needed no change — the `while`/`until`/`for` loop denies violate a 1-minute
floor just as they did a 10-minute one.

Two things worth carrying forward:
- **Attribute, don't assert.** Every one of the four sites stated a real
  FASRC rule in this repo's own voice with no link, which is why none of them
  could be checked against the source and all four drifted together.
- **Accuracy can loosen a guardrail.** Replacing an absolute "10 minutes"
  with "10-minute target, 1-minute floor" is more faithful but hands a model
  a range, and models optimise toward floors. The wording in all four files
  deliberately frames 10 minutes as what the agent *does* and 1 minute as a
  violation threshold, never as a budget. Re-read that framing next cycle
  rather than only re-checking the numbers.

**Open, not closed here:** `sbatch` pacing and the 10,000-job cap landed at
the user tier only. They are rate limits on shared scheduler state by the
same mechanism as the polling rule that stays managed, so there is an
argument for duplicating them into `etc/claude-code/CLAUDE.md` — especially
now that "a job ID is not a running job" (whose real value was deterring
resubmission of a job wrongly believed stuck) no longer sits there. Decided
user-tier-only for now; revisit.

### 2026-12-14

Trigger: user reports — Remote Control broken since managed-settings.json
deployment, and Slurm-poll guidance reported as over-restricting a workflow
manager (Snakemake) the agent had handed a run off to via `sbatch`. Closes
the 2026-11-16 "flagged for the deployer to decide" Remote Control item.

**Remote Control — `env`, _loosen_, decided.** Confirmed via current
Anthropic docs: `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` disables
feature-flag fetching, which Remote Control requires to register with and
poll the Anthropic API; no other managed setting (permission denies,
`disableBypassPermissionsMode`, `deniedMcpServers`) is involved. Removed
from both `etc/claude-code/managed-settings.json` and `global/settings.json`
(`managed ⊆ user` invariant). `DISABLE_TELEMETRY`/`DISABLE_ERROR_REPORTING`
stay — Remote Control works with only those set. **This is a deliberate
trade:** removing the var also re-enables auto-update, `/feedback`, release
notes, and PR badge checks, not just Remote Control — accepted in exchange
for Remote Control working, not a side effect that slipped through
unnoticed.

**Slurm poll cadence — `etc/claude-code/CLAUDE.md`, _tighten + scope_,
decided.** Two independent changes, not one:
1. **Cadence**: recommended cadence for the agent's own direct polling
   tightened from 10 to 3 minutes. The 1-minute floor is unchanged and
   still FASRC's own published cutoff. **The 3-minute figure is not yet on
   the public `responsibilities/` page** — it reflects a direct conversation
   with FASRC staff (2026-12-14); the user intends to update the public page
   later. The file attributes 3 minutes to that conversation, explicitly
   not to the page, so nothing misstates current published text. **Re-check
   this entry once the page updates** — the citation should then move from
   "staff conversation" to the page itself.
2. **Scope**: the cadence rule (both the 3-minute recommendation and,
   notably, *not* the 1-minute floor) binds only the agent's own direct tool
   calls. A workflow manager (Snakemake, Nextflow, …) the agent has already
   handed off to via `sbatch`, now polling Slurm on its own as an
   independent process, is bound only by the 1-minute floor. This is not a
   blanket exemption from FASRC's scheduler-respect policy for that
   process — tuning its own check interval is a workflow-configuration
   question outside this file's scope, not a loophole.

Carrying forward the "accuracy can loosen a guardrail" lesson from
2026-11-16: the 1-minute floor is still framed as a violation threshold, not
a target, in both the agent-direct and handed-off-workflow cases.
