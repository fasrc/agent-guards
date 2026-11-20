# Managed Claude Code templates

This directory mirrors the real managed-settings location on a
Cannon/FASSE node (`/etc/claude-code/`) so that what's here maps directly
onto what an FASRC administrator would place at that path — unlike
`global/` (which deploys to `~/.claude/`) or `per-project/` (which deploys
to a project's own `.claude/`), nothing here is copied anywhere by a user;
it only moves if FASRC staff choose to adopt it centrally.

- **`CLAUDE.md`** — ready-to-deploy content for `/etc/claude-code/CLAUDE.md`.
  This is the **primary** instruction file on the cluster, not a backstop:
  it loads before every user and project `CLAUDE.md`, cannot be excluded by
  `claudeMdExcludes`, and is the only one that reaches a user who has never
  created a `~/.claude/` — which is most users. It must therefore be
  complete and standalone, and it uses no `@`-imports (whether an import
  inside a managed file resolves per-user is undocumented; nothing here
  depends on the answer).

  Scoped to **FASRC policy**: what the institution requires of every agent on
  its clusters. Not cluster mechanics, environment setup, or per-account
  facts, and not a user's workflow preferences (git branching habits,
  package-manager choice), which stay at the user tier since a managed file
  can't know what an individual wants and shouldn't impose one.

  **`global/CLAUDE.md` depends on this file and does not restate it.** Both
  load in every session, so duplicating a rule costs every user context on
  every turn and creates a second place for it to drift. Two consequences:

  1. **Deploy this file before publishing a slimmed `global/`.** Otherwise a
     user who updates `~/.claude/` early sits in a window where neither tier
     carries policy. `global/account.md`'s `Managed tier present` field is the
     detection mechanism — when it reads `no`, `~/.claude/CLAUDE.md` tells
     Claude to say the policy tier is missing rather than proceed.
  2. **Every node needs it.** A node that misses the config-management run is
     a node with no policy tier and user files that assume one.

  **This file is guidance, not enforcement.** Anthropic's docs: *"Settings
  rules are enforced by the client regardless of what Claude decides to do.
  CLAUDE.md instructions shape Claude's behavior but are not a hard
  enforcement layer."* A user `CLAUDE.md` loads after it and can contradict
  it, and a session started with CLAUDE.md loading off drops this content too.
  The `claudeMd` key in `managed-settings.json` does **not** work around that
  — its documented precedence is "same as a managed CLAUDE.md file", i.e. the
  same loading pipeline, and it would trade reviewable Markdown for a JSON
  string with escaped newlines. Anything that must hold regardless belongs in
  `managed-settings.json` or a `PreToolUse` hook.
- **`managed-settings.json`** — ready-to-deploy content for
  `/etc/claude-code/managed-settings.json`. A subset of
  `permissions.deny` from [`../global/settings.json`](../global/settings.json),
  plus `disableBypassPermissionsMode`, the `env` pins, and
  `deniedMcpServers`. Named `managed-settings.json`, not `settings.json`, to
  match the real deploy filename.

  **It is deny-only. There is no `ask` array, deliberately.** An explicit
  `ask` rule is not auto-approved by *any* permission mode,
  `bypassPermissions` included, and a non-interactive run (`claude -p`,
  the SDK) denies anything that would prompt. Managed settings are
  unoverridable. Composed: **every entry in a managed `ask` array is a
  capability no scripted agent on the cluster can ever use.** That array
  is a one-way door, and it had 32 entries — among them `curl`, `wget`,
  `rsync`, and `apptainer exec`, i.e. most of what an agentic HPC
  workflow does.

  **The test every entry must pass: does FASRC restrict this for a human
  user?** If an ordinary unprivileged account may do it freely, an agent
  may too — and a managed rule forbidding it is this repo inventing
  policy FASRC does not have, made unoverridable cluster-wide. Applying
  it removed the transfer tools (`scp`/`sftp`/`rsync`/`globus`/`rclone`,
  all FASRC-documented), `ssh` (sanctioned by
  [kb/ssh-to-a-compute-node](https://docs.rc.fas.harvard.edu/kb/ssh-to-a-compute-node/.md)
  for monitoring your own running job), `chmod`/`chown`, `curl`/`wget`,
  containers, and `kubectl`/`terraform`/`cdk` — which were never FASRC
  infrastructure at all.

  What survives rests on three sources, and each `deny` entry maps to one:
  1. **Privileges the account does not have** — `sudo`, `dnf`/`yum`/`rpm`,
     `systemctl`. Denied rather than gated because a prompt could not ask
     anything useful.
  2. **[kb/ai-agents](https://docs.rc.fas.harvard.edu/kb/ai-agents/.md)** —
     "don't read or access data beyond what the current task needs", and a
     DUA breach caused by an agent is the account holder's liability. This
     is the one published clause that restricts an *agent* more than a
     human, and it is what makes the credential-read denies legitimate at
     machine scope. Note it restricts *reading* a secret, not *using*
     one — see "Using a credential" below.
  3. **Administrator judgement** — `Bash(nmap *)` only. `kb/acceptable-use`
     does not mention scanning, probing, or security tooling, so this entry
     has no citable FASRC source and is retained on the deploying
     administrator's authority. Recorded here so a future audit does not go
     looking for a URL that does not exist.

  **`~/.ssh` is not a blanket deny.** `kb/ssh-to-a-compute-node` requires
  the user to hold "a keypair in `$HOME/.ssh`" with "the public key added
  in `$HOME/.ssh/authorized_keys`", so an agent helping with that setup
  has to be able to see whether the keypair and entry exist.
  `Read(//**/.ssh/**)` blocked all of it, and `Read(//**/id_rsa*)` blocked
  `id_rsa.pub` via its trailing `*`. Both are replaced by private-key names
  without a trailing wildcard. Known cost: a private key with a
  non-standard name and no `.pem`/`.key` extension is readable. The proper
  fix is OS-level (`sandbox.filesystem.denyRead` with an `allowRead`
  carve-out for `authorized_keys`/`config`/`known_hosts`, as
  `global/settings.json` now does); `sandbox` stays out of the managed tier
  for now.

  **Using a credential is not restricted; reading one is.** The deny set
  does not stop anyone storing or using an API key or GitHub PAT —
  `Read`/`Edit` rules bind Claude's *file tools*, not a user's shell, and
  not a secret's use. An automated run authenticates normally: a
  `GIT_ASKPASS`/`credential.helper` script is best (no token in any
  command text, so none can leak into a transcript via an error message),
  or an exported variable the job script sets before invoking `claude -p`,
  which the shell expands without Claude seeing the value. What an agent
  must **not** do is reach for `cat` because `Read` was denied — that is
  routing around a denial, which the managed `CLAUDE.md` forbids.

  **`allowManagedPermissionRulesOnly` is deliberately NOT set here.** It
  reads as a narrow "managed rules win" lock, but its documented effect is
  total: Claude Code "then ignores `allow`, `ask`, and `deny` rules in
  user, project, local, and `--settings` files, ... hides the always-allow
  choices in permission prompts, and stops saving new rules"
  ([settings reference](https://code.claude.com/docs/en/settings-reference#allowmanagedpermissionrulesonly)).
  Setting it would silently void all 29 `allow` entries in
  `../global/settings.json` cluster-wide — `module load *`, `sacct *`,
  `git status`, `Read(//n/holylabs/**)`,
  `WebFetch(domain:docs.rc.fas.harvard.edu)` — with the always-allow
  choice hidden, so each would prompt on every call with no way for a user
  to suppress it. It would also break the documented PAT workflow, which
  depends on the narrowly-carved `Bash(grep * ~/.gh-pat-store/*)` allow
  surviving the `*secret*` deny.

  Omitting it costs essentially nothing: managed settings already sit
  above every other source, so the `deny`/`ask` arrays below still bind
  and no user file can loosen them. A user `allow` cannot widen them
  either — rules evaluate `deny` → `ask` → `allow`, first match wins, so
  `ask` beats a lower-tier `allow` unconditionally. The key's only added
  effect is suppressing the user tier wholesale, which is precisely what
  the proposal's out-of-scope table rejects ("a managed `allow` is
  *equally* unoverridable ... would make things worse rather than
  better").

- **`managed-settings.d/`** — the optional drop-in directory, for the one
  axis where Cannon and FASSE genuinely differ. It ships with **no `*.json`
  fragment**; see [`managed-settings.d/README.md`](managed-settings.d/README.md)
  for the merge semantics, why the FASSE slot is deliberately unfilled, and
  the two fleet-wide failure modes (a malformed fragment stops Claude Code
  starting; an unreadable one fails open silently).

## Deploying it

Two things that are not obvious and are both fleet-wide:

- **Mode `0644`, owner `root`.** "If the operating system denied the read,
  for example on a root-only file, every session starts without that
  source's policies." A `0600` managed file therefore **fails open, in
  silence** — the most dangerous way to get this wrong, because the policy
  looks deployed.
- **A malformed file stops Claude Code from starting**, "even when another
  admin source delivers a valid policy." Validate as JSON in CI before it
  reaches a node image.

Confirm on a node with `/status`, which names the source and reports
`(file)`, `(drop-ins)`, or `(file + drop-ins)`. `claude doctor` also names
the source and key when a managed value is not the one in force.

## Relationship to the existing proposal

[`../docs/managed-deployment-proposal.md`](../docs/managed-deployment-proposal.md)
already asks FASRC staff to deploy the permission arrays now captured in
`managed-settings.json`, and it previously deferred a managed `CLAUDE.md` as
out of scope. This directory now ships both pieces together. Before either
file is adopted, re-read that proposal's "Blast radius" and "What we commit
to before deployment" sections: the same CI/review/versioning
prerequisites apply here, now covering two files instead of one.

## What's intentionally not here

Everything else in `global/` — the skill, `account.md`,
`settings.local.json`, the `allow` array, `theme`, `sandbox`, and the `hooks`
key with its `global/hooks/` scripts — stays at the user tier, for the reasons
already given in the proposal's "Explicitly out of scope" table. This directory
doesn't restate that reasoning; it only adds the `CLAUDE.md` half the proposal
left out.

**`env` and `deniedMcpServers` moved from that list into `managed-settings.json`.**
Both are site policy rather than preference, and both work at this tier: `env`
merges per variable across admin sources, and `deniedMcpServers` merges from
every source, so the managed copy is enforcement a user can't edit away. They
are **mirrored**, not moved — the user-tier copies stay in `global/settings.json`.

**Why settings are mirrored when the two `CLAUDE.md` files are not.** The
`CLAUDE.md` split exists because both files load into context every turn, so a
duplicated rule is a per-turn tax on every user. Settings files never enter
context: duplication is free at runtime, and Anthropic's merge semantics make it
strictly safer — list keys "combine the entries from every source" and lock keys
"apply the strictest value any source sets". A node that misses the deploy still
has the user-tier denies. The invariant to hold here is **managed ⊆ user**, not
"one rule, one tier".

**`allowManagedMcpServersOnly` is deliberately absent, and was removed from
`global/settings.json` rather than promoted here.** Its name suggests it locks
MCP to the `allowedMcpServers` list; it does not. It locks to `managedMcpServers`
— a different key this repo has never defined — and it makes Claude Code ignore
`deniedMcpServers` in user, project, and local settings. Setting it here with no
`managedMcpServers` list would leave no MCP servers available to anyone on Cannon
or FASSE, while disabling the three denies it was meant to reinforce.

`hooks` is worth one line here anyway, because it's the one entry whose
absence looks like an oversight rather than a decision: a `PreToolUse` hook
is the only mechanism that can enforce a rule needing runtime state (the
cross-call Slurm query cadence, for instance, which no permission glob can
count). It is deliberately absent all the same — see the proposal's table
row for why, in short: our hooks resolve through `$HOME`, so managing them
would have root-owned policy run a user-writable script.

That blocker is fixable by whoever deploys this: a root-owned
`/etc/claude-code/hooks/` directory, with the managed `hooks` key pointing at
it, removes the user-writable-script problem entirely. Doing so is the only
way to turn the cross-call Slurm-poll cadence from a request into a control,
since counting query frequency needs state no permission glob has. It's a
materially bigger ask than shipping two text files — it means putting
executable code in the node image — so it belongs in its own cycle, not this
one. Two unknowns to close first, both from the proposal: whether a missing or
non-executable hook script fails open or closed, and that `disableAllHooks:
true` unloads managed hooks too.
