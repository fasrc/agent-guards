# Managed Claude Code templates

This directory mirrors the real managed-settings location on a
Cannon/FASSE node (`/etc/claude-code/`) so that what's here maps directly
onto what an FASRC administrator would place at that path — unlike
`global/` (which deploys to `~/.claude/`) or `per-project/` (which deploys
to a project's own `.claude/`), nothing here is copied anywhere by a user;
it only moves if FASRC staff choose to adopt it centrally.

- **`CLAUDE.md`** — ready-to-deploy content for `/etc/claude-code/CLAUDE.md`.
  Scoped to rules worth *guaranteed, unoverridable delivery*: hard
  safety/compliance invariants and cluster-infrastructure facts that hold
  for every agent regardless of user/project configuration — not cluster
  mechanics, environment setup, or per-account facts, and not a user's
  workflow preferences (e.g. git branching habits, package-manager
  choice), which stay at the user/project tier since a managed file can't
  know what an individual user wants and shouldn't impose one.
- **`managed-settings.json`** — ready-to-deploy content for
  `/etc/claude-code/managed-settings.json`. A subset of the
  `permissions.deny`/`ask` arrays from [`../global/settings.json`](../global/settings.json) —
  infrastructure-level and credential/security rules only, with
  workflow-preference entries (package installs, git push target) left
  out for the same reason as above — plus `disableBypassPermissionsMode`,
  which only becomes policy rather than preference at this tier. Named
  `managed-settings.json`, not `settings.json`, to match the real deploy
  filename and avoid confusion with this repo's other `settings.json`
  templates.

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
`settings.local.json`, the `allow` array, `theme`, `env`, `deniedMcpServers`,
and the `hooks` key with its `global/hooks/` scripts — stays at the user
tier, for the reasons already given in the proposal's "Explicitly out of
scope" table. This directory doesn't restate that reasoning; it only adds
the `CLAUDE.md` half the proposal left out.

`hooks` is worth one line here anyway, because it's the one entry whose
absence looks like an oversight rather than a decision: a `PreToolUse` hook
is the only mechanism that can enforce a rule needing runtime state (the
cross-call Slurm query cadence, for instance, which no permission glob can
count). It is deliberately absent all the same — see the proposal's table
row for why, in short: our hooks resolve through `$HOME`, so managing them
would have root-owned policy run a user-writable script.
