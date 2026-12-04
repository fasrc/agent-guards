# `managed-settings.d/` — per-cluster policy fragments

This directory mirrors the optional drop-in location Claude Code reads
alongside `managed-settings.json`, in the same system directory
(`/etc/claude-code/` on Linux). It exists so that **the one fact that
genuinely differs between clusters (e.g. O2 and Longwood) can be
expressed without forking the base file**.

It currently contains **no `*.json` fragment**, deliberately. See
"The per-cluster slot" below.

## How Claude Code combines these

Quoted from
<https://code.claude.com/docs/en/managed-settings>, not paraphrased:

- "Claude Code merges `managed-settings.json` first, then every `*.json`
  file in the directory in alphabetical order. Name the files with
  numeric prefixes to control the order, such as `10-telemetry.json` and
  `20-security.json`. Claude Code ignores hidden files and files that
  don't end in `.json`."
- **Lists** — "such as `permissions.deny` … the two lists combine, with
  duplicates removed."
- **Single values** — "the later file's value replaces the earlier one."
- **Nested blocks** — "such as `env` or `sandbox`: the two blocks merge
  key by key."

Two consequences that shape what belongs here:

1. **A fragment can only add restrictions, never remove one.** The base
   file must therefore hold the *intersection* of what is true on both
   clusters, and a fragment holds a cluster's additions. There is no way
   to relax a base rule from a drop-in.
2. **`managedSourcesBehavior` is irrelevant here.** The base file and the
   drop-ins are a single managed *source* (rank 3), always merged with
   each other. That key governs composition *across* source types —
   remote settings, MDM, files, registry — and is not set by this repo.

This `README.md` does not end in `.json`, so Claude Code ignores it.

## The per-cluster slot

The intended use is a fragment such as `20-<cluster>.json`, deployed to
one cluster's nodes only, expressing any restriction that cluster places
on its users that the others do not — most plausibly around data egress
for a cluster that holds higher-security data.

**It is not written, and must not be written from recollection.** Every
entry in this repo's managed tier has to name an HMS RC page that restricts
the behaviour for a *human* user; absent that, a managed `deny` is this
repo inventing policy HMS RC does not have, made unoverridable and
un-automatable cluster-wide. Two entries in the first draft of the base
file failed exactly that test and were removed.

Before adding a fragment here:

1. Read that cluster's documentation and confirm with HMS data
   governance what it actually restricts.
2. Check that an approved transfer path does not exist that the rule
   would block. A managed `deny` is absolute — no lower tier can carve an
   exception out of it.
3. **If nothing is found, ship no fragment.** An empty or placeholder
   drop-in is pure drift surface.

## Deployment notes

Both failure modes below are fleet-wide, so they are worth stating here
rather than only in the proposal:

| Requirement | Consequence if violated |
|---|---|
| Validate every file in this directory as JSON in CI before it reaches a node image | A malformed fragment stops Claude Code from starting, "even when another admin source delivers a valid policy" |
| Deploy `0644 root:root`, not `0600` | A fragment the OS won't let a user read fails open, silently — "every session starts without that source's policies" |

Confirm on a node with `/status`, which reports `(file)`, `(drop-ins)`,
or `(file + drop-ins)`.
