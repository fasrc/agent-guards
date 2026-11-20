# Proposal: deploy `agent-guards` permission rules as managed settings

**To:** FAS RC Research Computing staff
**From:** maintainers of [`fasrc/agent-guards`](https://github.com/fasrc/agent-guards)
**Status:** proposal — nothing in this repository depends on it being accepted

---

## The ask, stated narrowly

Deploy the `permissions.deny` array from
[`etc/claude-code/managed-settings.json`](../etc/claude-code/managed-settings.json)
to the managed settings location on Cannon login and compute nodes:

```
/etc/claude-code/managed-settings.json
```

**Deny only — there is no `ask` array, deliberately.** An earlier draft asked for
one; see "What the rules actually are" for why we withdrew it. Two deployment
details that are easy to get wrong and both fleet-wide: the file must be
**world-readable** (a root-only file *fails open, silently* — "every session
starts without that source's policies"), and a **malformed** file stops Claude
Code from starting entirely, "even when another admin source delivers a valid
policy."

Optionally alongside one key that only becomes meaningful at this tier:

- `disableBypassPermissionsMode: "disable"` — already in our file, and it does work from
  user settings ("a user can set it in their own settings to lock themselves out of bypass
  mode"). But self-imposed and site-imposed are different things: at user tier the user
  who set it can also delete it. Managed is the only placement where it's a policy rather
  than a preference.

  **It goes *inside* the `permissions` block, not at the top level** — the schema defines
  it only as `permissions.disableBypassPermissionsMode`, and a top-level copy is silently
  ignored rather than rejected. We shipped it in the wrong place until
  [#69](https://github.com/fasrc/agent-guards/pull/69) caught it, so the shape is worth
  stating explicitly rather than leaving to inference:

  ```json
  {
    "permissions": {
      "disableBypassPermissionsMode": "disable",
      "deny":  [ "..." ],
      "ask":   [ "..." ]
    }
  }
  ```

**Please do not add `allowManagedPermissionRulesOnly`.** An earlier draft of this
proposal listed it here as a second optional key, on the strength of its one-line
summary ("makes managed settings the only settings source of permission rules"). That
reading was wrong, and we withdrew it. Its documented effect is total: Claude Code
"then ignores `allow`, `ask`, and `deny` rules in user, project, local, and
`--settings` files, ignores `--allowedTools`, hides the always-allow choices in
permission prompts, and stops saving new rules"
([settings reference](https://code.claude.com/docs/en/settings-reference#allowmanagedpermissionrulesonly)).

On this cluster that would void all 29 `allow` entries users rely on — `module load *`,
`sacct *`, `git status`, `Read(//n/holylabs/**)`,
`WebFetch(domain:docs.rc.fas.harvard.edu)` — and, with the always-allow choice hidden,
each would prompt on every single call with no way to suppress it. It would also push
users *toward* the Slurm controller: `sacct` reads the accounting database, so FASRC
holds it outside the 10-minute controller cadence (at once per minute,
[kb/responsibilities](https://docs.rc.fas.harvard.edu/kb/responsibilities/.md)) and we
allow-list it to keep it the path of least resistance — but it would start prompting
while `squeue` prompts identically.

Omitting it costs nothing we're asking for. Managed settings already outrank every other
source, so the `deny`/`ask` arrays bind regardless, and a user `allow` cannot widen them
(rules evaluate `deny` → `ask` → `allow`, first match wins, so a managed `ask` beats a
lower-tier `allow` unconditionally).

**That is the whole request.** Everything else in this repository stays exactly where it
is — copied into each user's own `~/.claude/` by that user, as today. The out-of-scope
list below is exhaustive and deliberate.

We are **not** asking for a container, a module, a wrapper script, or any change to how
Claude Code is installed.

## Why managed rather than per-user

Three reasons, in descending order of importance.

**1. It is the only tier where a denial cannot be edited away.** Managed settings apply
"above every other level, so no user, project, local, or `--settings` value overrides
them." Today the same rules live in each user's own `~/.claude/settings.json`, which that
user can edit, truncate, or simply never install. For rules whose entire purpose is to
stop a credential read or an accidental `rm -rf`, self-service enforcement is the weakest
possible arrangement.

**2. It fixes distribution, which currently doesn't work.** The deployment mechanism today
is "copy these files into your home directory." On the one account we can observe closely,
the deployed copy has drifted from the repository **four separate times** — each time
silently, each time leaving the user running stale rules while believing otherwise. A
central file has no drift mode.

**3. Some of what we've written only functions when managed.** While preparing this
proposal we found that `global/settings.json` set `allowManagedMcpServersOnly: true` —
which is a **managed-only key**. Per the documentation, Claude Code "reads the following
keys only from a managed source; placing them in user or project settings files has no
effect." So that line was inert, and there was no way to make it work from the user tier.

**That key has since been removed rather than promoted**, after reading what it actually
does: it locks MCP usage to the `managedMcpServers` list — a *different* key this
repository has never set — and it makes Claude Code ignore `deniedMcpServers` in user,
project, and local settings. Enabling it with no `managedMcpServers` defined would have
left **no MCP servers available to anyone on the cluster**, while simultaneously
disabling the three denies it was sitting next to. The MCP posture we actually want is
narrower: `deniedMcpServers` (`filesystem`/`shell`/`puppeteer`) is now mirrored into
`managed-settings.json`, where it binds and merges from every source, and users keep the
ability to add their own servers. Treat this as the worked example of why a managed-only
key should be *understood* before it is activated, not merely relocated. Several adjacent
controls are in the same category:
`allowManagedPermissionRulesOnly`, `allowManagedHooksOnly`,
`sandbox.filesystem.allowManagedReadPathsOnly`,
`sandbox.network.allowManagedDomainsOnly`. A site that wants any of these has to deploy
them centrally; there is no user-tier equivalent.

## What the rules actually are

**One array: `deny`.** [`etc/claude-code/managed-settings.json`](../etc/claude-code/managed-settings.json)
carries no `ask` array at all, and that omission is the central design decision
rather than an oversight.

**Why no `ask`.** An explicit `ask` rule is not auto-approved by *any* permission
mode, `bypassPermissions` included; a non-interactive run (`claude -p`, the Agent
SDK) denies anything that would prompt; and managed settings cannot be overridden
by any lower tier or CLI flag. Composed, **every entry in a managed `ask` array is
a capability no scripted agent on Cannon or FASSE could ever use.** An earlier
draft of this proposal asked you to deploy 32 such entries, including `curl`,
`wget`, `rsync`, and `apptainer exec` — which is most of what an agentic HPC
workflow consists of. We withdrew that half of the request rather than ask you to
make it permanent cluster-wide. This also matters because `--bare`, "the
recommended mode for scripted and SDK calls" and slated to become the default for
`-p`, skips CLAUDE.md entirely — so for scripted runs `managed-settings.json` is
the only policy carrier that arrives at all.

**The test each remaining entry passes: does FASRC restrict this for a human
user?** If an ordinary unprivileged account may do it, an agent may too, and a
managed rule forbidding it would be us inventing policy you do not have. Applying
that test removed the transfer tools (`scp`/`sftp`/`rsync`/`globus`/`rclone` —
documented and recommended by FASRC), `ssh` (sanctioned by
[kb/ssh-to-a-compute-node](https://docs.rc.fas.harvard.edu/kb/ssh-to-a-compute-node/.md)
for monitoring one's own running job), `chmod`/`chown`, `curl`/`wget`, containers,
and `kubectl`/`terraform`/`cdk`, which were never FASRC infrastructure. It also
removed `nc`/`telnet`/`ftp`/`sshpass`, which an earlier draft denied as "AUP
violations" — [kb/acceptable-use](https://docs.rc.fas.harvard.edu/kb/acceptable-use/.md)
does not mention scanning, probing, or security tooling, and the `ftp` entry would
have made anonymous FTP to NCBI impossible. All of these now sit in the *user*
tier, where the person affected can lift them for their own automated run.

What remains rests on three sources:

- **Privileges the account does not have** — `sudo`, `dnf`/`yum`/`rpm`,
  `systemctl`. Denied rather than gated because approving them is meaningless on
  an unprivileged account.
- **[kb/ai-agents](https://docs.rc.fas.harvard.edu/kb/ai-agents/.md)** — reads of
  credential material: `.env`, `secrets/**` and `.secrets/**`, private keys and
  GPG, cloud credentials (`.aws`, `.kube`, `.config/gcloud`, `.azure`, Docker
  config), git and network credentials (`.git-credentials`, `.netrc`),
  language-ecosystem tokens (`.pypirc`, `.npmrc`, `.Renviron`),
  research-data-transfer credentials (`.irods`, `.globus*`, `.ncbi`, `*.ngc`),
  database credentials (`.pgpass`, `.my.cnf`), shell history, and anything named
  `*credentials*`/`*secret*`/`*_token`; plus `env`/`printenv`/`set`. This is the
  one published clause that restricts an agent *more* than a human — "don't read
  or access data beyond what the current task needs", with DUA breach as the
  account holder's liability — which is what makes these legitimate at machine
  scope. It restricts *reading* a secret, not *using* one: an automated run
  still authenticates normally via a credential helper or an exported variable.
- **Administrator judgement** — `Bash(nmap *)` alone, with no citable FASRC page
  behind it. Flagged as such rather than dressed up with a source.

All `Read`/`Edit` patterns are anchored `//**/…` — absolute from the filesystem root — so
they apply in every directory rather than only the one a session happened to start in.

**`~/.ssh` is no longer a blanket deny**, because `kb/ssh-to-a-compute-node`
requires users to maintain a keypair and an `authorized_keys` entry, and an agent
helping with that has to be able to see whether they exist. Private keys are
denied by name; `authorized_keys`, `config`, `known_hosts`, and `*.pub` are
readable.

## Explicitly out of scope

Every file in `global/` and every key in `global/settings.json` is either requested above
or listed here. Nothing is unaccounted for.

| Not requested | Why |
|---|---|
| **`permissions.allow`** | A managed `allow` is *equally* unoverridable. Forcing `Read(//n/holylabs/**)` on every account, with no way for a lab holding more sensitive data to narrow it, would make things worse rather than better. This belongs at user tier — which is also why `allowManagedPermissionRulesOnly` must stay unset, since it would void the user tier's `allow` list rather than leave it alone. See the warning under "The ask, stated narrowly". |
| **A managed `CLAUDE.md`** (at `/etc/claude-code/CLAUDE.md`) | **No longer deferred — now in scope, as its own file rather than a copy of `global/CLAUDE.md`.** See [`etc/claude-code/CLAUDE.md`](../etc/claude-code/CLAUDE.md). The earlier objection stands and is worth restating: a managed CLAUDE.md is delivered to everyone and "cannot be excluded by individual settings," but the documentation is explicit that Claude "treats them as context, not enforced configuration. To block an action regardless of what Claude decides, use a PreToolUse hook instead." So it buys guaranteed *delivery* of prose, not enforcement — which is why it ships alongside `managed-settings.json` rather than instead of it. What changed: the file is now scoped to FASRC policy only and is complete standalone, because it is the only instruction file that reaches the majority of users who never create a `~/.claude/`. `global/CLAUDE.md` was slimmed to the account layer and no longer restates any of it. Packaging note: the `claudeMd` key can embed this content directly in `managed-settings.json` (one file to deploy instead of two), but it turns reviewable Markdown into a JSON string with escaped newlines, and its precedence is documented as "same as a managed CLAUDE.md file" — so it offers no resilience advantage. We recommend the separate file. |
| **`sandbox`** | Not requested here, but the one entry on this list we'd actively encourage you to look at separately. It is the only *real* enforcement in the file — `permissions` rules match the command text Claude writes, so `Bash(curl *)` misses `/usr/bin/curl` and `sh -c 'curl …'`, whereas `sandbox.filesystem.denyRead` blocks the read at the OS level regardless of how it's spelled. Ours sets `enabled: true` plus a `denyRead` list mirroring the credential paths in `deny`. We're leaving it out of this ask because sandboxing changes what *legitimate* work can do (a user whose job genuinely needs one of those paths has no recourse against a managed value), and because it deserves its own evaluation rather than riding along with a permission-list request. The two managed-only sandbox locks (`sandbox.filesystem.allowManagedReadPathsOnly`, `sandbox.network.allowManagedDomainsOnly`) are in the same category. |
| **`hooks`** (and the `global/hooks/` scripts it points at) | Not requested, and not a close call. `hooks` *is* deliverable at this tier, but our two scripts are wired as `$HOME/.claude/hooks/…`, which under a managed file would mean root-owned policy executing a **user-writable** script — the user could edit the very thing meant to constrain them. A managed hook would need a root-owned `/etc/claude-code/hooks/` path and a way to ship executable code in the node image, which is a materially bigger ask than a JSON file and is not what this proposal is for. Two further unknowns we'd want closed first: whether a *missing or non-executable* hook script fails open or closed (undocumented — if closed, a bad deploy breaks every Bash call fleet-wide), and that `disableAllHooks: true` unloads managed hooks too, so a hook is an enforcement aid rather than a boundary. These stay at user tier. |
| **`global/account.md`**, **`global/settings.local.json`** | Per-account by construction — identity, group, default partition, lab storage paths. Meaningless at machine scope. |
| **`theme`** | User preference. Managing it would be intrusive for no benefit. |
| **`env`** (telemetry/traffic keys), **`deniedMcpServers`** | Defensible as site policy and we'd accept them being included, but they work fine at user tier, so we're not asking. `deniedMcpServers` in particular "still merges from all sources." |
| **`allowedMcpServers`** | Still empty (`[]`) in our file. **Open question we'd like your read on**: the documented default is "unset, so every MCP server is available," but the docs never say what an explicit empty array does. If `[]` reads as "allowlist of nothing," our own user-tier file already blocks every MCP server, which is not the posture we intend and would make `deniedMcpServers` redundant. We've left it as-is rather than change behaviour on a guess. Not something we're asking you to adopt as written. |
| **`$schema`** | Structural. Present in all four settings files so editors and CI validate what the schema can validate. |
| **`global/skills/cannoncluster/`** | A skill, not settings. Loaded from the user's own `~/.claude/skills/`; no managed equivalent is being requested. |
| **FASSE** | A separate environment and a separate decision. We are not proposing that acceptance here implies anything for FASSE. If you do adopt it there, the structure is already in place: `/etc/claude-code/managed-settings.d/` takes a FASSE-only fragment that *adds* to the base file (lists "combine, with duplicates removed"; a fragment can never relax a base rule). We have deliberately shipped **no** fragment — we are not drafting Level-3 egress rules from outside your data-governance process. See [`etc/claude-code/managed-settings.d/README.md`](../etc/claude-code/managed-settings.d/README.md). |
| **`permissions.ask`** | Withdrawn from this request. Every entry would be permanently un-automatable cluster-wide, and nothing that was in it survived the "does FASRC restrict this for a human user?" test. Those entries now live in the user tier, where the person affected can lift them. |
| **`strictPluginOnlyCustomization`** | Never set this. It blocks skills, agents, hooks, and MCP servers from user *and* project sources, which would stop the `cannoncluster` skill loading for every user on the cluster. Listed here because, unlike the other managed-only locks, its name gives no hint of that blast radius. |

## Delivery, including the part that isn't easy

- **Login nodes** can take an ordinary configuration-management drop. The documentation
  names MDM, Group Policy, Ansible "or similar tools"; a file resource in whatever manages
  `bosloginXX`/`holyloginXX` is sufficient. There is also an optional
  `/etc/claude-code/managed-settings.d/` drop-in directory if you'd rather compose the
  policy from fragments than own a single file.
- **Compute nodes are the awkward half.** A session frequently starts inside an
  allocation, so the rules need to be present on the compute node too — and a per-job node
  can't be reached after the fact. That means baking the file into the node image rather
  than dropping it on a running host. We don't know your image pipeline well enough to
  say how much work that is; it may be the deciding factor, and if it makes the whole
  thing impractical we'd rather hear that early.
- **Precedence within managed sources**: if FAS RC ever also delivers settings via the
  claude.ai console or MDM, note that the default `managedSourcesBehavior` is
  `"first-wins"` — Claude Code uses the highest-ranked source that delivers any policy key
  and ignores the rest. Setting it to `"merge"` in the highest-ranked source combines them.

## Blast radius — the honest part

Today a defect in these rules affects the handful of people who have copied them. Under
this proposal it affects every Claude Code user on the cluster.

That is not hypothetical. In September 2026 we found and fixed a real defect in exactly
these rules ([PR #36](https://github.com/fasrc/agent-guards/pull/36)): three `deny`
entries were written as bare relative patterns (`Read(.env)`), which anchor to the
*current directory*, so they only ever protected whichever directory a session started in
rather than every project. That bug was live for weeks. Under managed deployment it would
have been live for everyone, and we would not have found it any faster.

We think the right response is for us to close the gaps that let that happen, before you
deploy anything — not to ask you to absorb the risk.

## What we commit to before deployment

These are prerequisites we're volunteering, not conditions you should have to impose:

1. **Automated validation in CI.** The repository currently has none; our own
   contributor guidance previously forbade adding any, which made this commitment
   undeliverable as written. That was resolved by narrowing the rule: building,
   packaging and unit-testing the templates stays out of scope, validating them does
   not. Before we'd ask you
   to deploy, CI will assert on every change that: the JSON parses; every rule in the
   prose policy has a matching entry in the correct permissions array and vice versa; no
   `Read`/`Edit` deny rule is relative-anchored (the #36 defect, permanently guarded);
   **every key sits where it actually takes effect**, checked against an explicit
   allowlist of valid top-level keys (the #69 defect, see below); and the shell helpers
   pass `shellcheck`.

   That key-placement check needs its own assertion because **schema validation does not
   catch it**. The published schema
   ([`claude-code-settings.json`](https://json.schemastore.org/claude-code-settings.json))
   sets `additionalProperties: true` at the top level and `false` inside `permissions`.
   We tested all four cases against it:

   | case | caught by schema? |
   |---|---|
   | `disableBypassPermissionsMode` at top level (the #69 defect) | **no** |
   | an invented or misspelled top-level key | **no** |
   | a bogus key inside `permissions` | yes |
   | the corrected, nested form | n/a — valid |

   So any key placed or spelled wrongly at the top level is silently inert and passes
   every automated check we had planned. That matters disproportionately here because
   several keys we care about fail exactly that way rather than erroring —
   `allowManagedMcpServersOnly` sat inert at user tier until we removed it, and
   #69 was the same shape. All four settings files now carry a `$schema` line so editors
   and CI catch what the schema *can* catch; the top-level allowlist covers the rest.
2. **Tagged releases and a CHANGELOG.** You need to be able to say which version is
   deployed and what changed between versions. Neither exists today.
3. **A second reviewer.** 144 of the repository's 149 commits are from one author; the
   remaining 5 are from one FASRC staff member, and no change has gone through a
   systematic review by anyone else. A standard intended for every unprivileged FAS RC
   account should have more than one person's judgement in it, and managed deployment is
   the point at which that stops being a theoretical objection. (Counts as of
   2026-11-13 — if they look stale when you read this, they are; the argument doesn't
   depend on the exact figures.)

## One question we can't answer ourselves

If a managed `/etc/claude-code/CLAUDE.md` is ever deployed (not part of this request, but
relevant to the design): **does an `@~/.claude/account.md` import inside it resolve to the
invoking user's home directory?**

Our whole per-account layer depends on that import resolving per-user. We can't test it —
`/etc` isn't ours to write, and `$HOME` is read-only inside a Claude Code session. With
root it's a one-minute check: drop a one-line file at that path containing the import, run
`claude` as two different users, and see whether each picks up their own `account.md`.

If the answer is no, the per-account layer needs redesigning before a managed CLAUDE.md
could ever work, and we'd want to know that now rather than later. Purely informational —
nothing in this proposal is blocked on it.

## Verification and rollback

- **Confirm it's in force**: run `/status` inside Claude Code on a target node. The
  `Setting sources` line will show `Enterprise managed settings (file)`. `claude doctor`
  also names the source and key when a managed value isn't the one in force.
- **Spot-check behaviour**: reading `~/.aws/credentials` should be refused outright;
  `chmod 755 x` and `git push origin main` should prompt; `git diff` and `git status`
  should not.
- **Rollback** is removing the file. There is no state to unwind, no migration, and no
  user-visible artifact left behind.
- **If you'd rather ship one artifact than two**, a `claudeMd` key can carry managed
  CLAUDE.md content inline inside `managed-settings.json` — noted for completeness, though
  we're not requesting the CLAUDE.md half.

## Why not the containerised approach

For contrast: [`ycrc/claude-mod`](https://github.com/ycrc/claude-mod) (Yale) solves the
same problem by shipping an Apptainer container plus an EasyBuild module plus a host-side
launcher, with managed settings baked into a read-only image. It is a stronger boundary
than what we're proposing — the filesystem is empty by default rather than merely
policy-restricted.

We're not proposing it because it's a different kind of project: it requires an
administrator-owned distribution channel, it changes how users invoke Claude Code
(`module load`), and it makes the guardrails inseparable from a specific container build.
`agent-guards` is deliberately a set of configuration templates that an unprivileged
account can adopt on its own. Managed settings are the one piece that genuinely cannot be
done from an unprivileged account — which is why it's the only thing we're asking for.

---

## References

Every path and key above is quoted from the current documentation rather than from
memory:

- Managed settings, delivery mechanisms, managed-only keys, `managedSourcesBehavior`:
  <https://code.claude.com/docs/en/managed-settings>
- Settings precedence and the exceptions to it:
  <https://code.claude.com/docs/en/settings>
- Permission rule syntax, path anchoring, `deny`→`ask`→`allow` evaluation order, and the
  limits of command-text matching: <https://code.claude.com/docs/en/permissions>
- CLAUDE.md locations, load order, and the context-not-enforcement caveat:
  <https://code.claude.com/docs/en/memory>
