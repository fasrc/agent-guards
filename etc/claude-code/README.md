# Managed Claude Code templates (draft)

This directory is a **draft template**, not a deployed artifact. It mirrors
the real managed-settings location on a Cannon/FASSE node
(`/etc/claude-code/`) so that what's here maps directly onto what an FASRC
administrator would actually place at that path — unlike `global/` (which
deploys to `~/.claude/`) or `per-project/` (which deploys to a project's own
`.claude/`), nothing here is copied anywhere by a user; it only moves if
FASRC staff choose to adopt it centrally.

- **`CLAUDE.md`** — candidate content for `/etc/claude-code/CLAUDE.md`.
  Filtered from [`../global/CLAUDE.md`](../global/CLAUDE.md) down to rules
  worth *guaranteed, unoverridable delivery*: hard safety/compliance
  invariants, not cluster mechanics or per-account facts. See the file's
  own header for the full scoping rationale and an open question that
  needs resolving before this is relied on.
- **`managed-settings.json`** — candidate content for
  `/etc/claude-code/managed-settings.json`. The `permissions.deny`/`ask`
  arrays from [`../global/settings.json`](../global/settings.json),
  verbatim, plus the two keys that only take effect at this tier
  (`allowManagedPermissionRulesOnly`, `disableBypassPermissionsMode`).
  Named `managed-settings.json`, not `settings.json`, to match the real
  deploy filename and avoid confusion with this repo's other
  `settings.json` templates.

## Relationship to the existing proposal

[`../docs/managed-deployment-proposal.md`](../docs/managed-deployment-proposal.md)
already asks FASRC staff to deploy the permission arrays now captured in
`managed-settings.json`, and it explicitly deferred a managed `CLAUDE.md` as
out of scope. This directory is the first concrete draft of both pieces
together — input for staff evaluating what a managed deployment would look
like, not a decision to proceed with the `CLAUDE.md` half that the proposal
deferred. Before either file is adopted, re-read that proposal's "Blast
radius" and "What we commit to before deployment" sections: the same CI/
review/versioning prerequisites apply here, now covering two files instead
of one.

## What's intentionally not here

Everything else in `global/` — the skill, `account.md`,
`settings.local.json`, the `allow` array, `theme`, `env`, `deniedMcpServers`
— stays at the user tier, for the reasons already given in the proposal's
"Explicitly out of scope" table. This directory doesn't restate that
reasoning; it only adds the `CLAUDE.md` half the proposal left out.
