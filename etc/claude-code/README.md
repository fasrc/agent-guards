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
  out for the same reason as above — plus the two keys that only take
  effect at this tier (`allowManagedPermissionRulesOnly`,
  `disableBypassPermissionsMode`). Named `managed-settings.json`, not
  `settings.json`, to match the real deploy filename and avoid confusion
  with this repo's other `settings.json` templates.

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
`settings.local.json`, the `allow` array, `theme`, `env`, `deniedMcpServers`
— stays at the user tier, for the reasons already given in the proposal's
"Explicitly out of scope" table. This directory doesn't restate that
reasoning; it only adds the `CLAUDE.md` half the proposal left out.
