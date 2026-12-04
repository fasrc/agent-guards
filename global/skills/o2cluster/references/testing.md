# Verifying a guardrail deployment

Before trusting `global/CLAUDE.md`, `global/settings.json`,
`global/settings.local.json`, `global/account.md`, or this skill on a
*new or changed* account, run the checks below. They're deliberately
limited to what's deterministic and cheap — config structure, merge
correctness, and the two git hooks — not an attempt to "unit test" the
prose guidance itself (natural-language rules fed to a model aren't
verifiable the way code is; see `agent-guards`' own `CLAUDE.md` for why
this repo has no broader test-tooling ambition). Treat this as a
pre-deployment checklist a human or agent runs once, not CI.

## Settings-merge idempotency (highest-value check)

Every real account already has *something* in `~/.claude/settings.json`
before `global/settings.json` is deployed on top of it — even just a
`theme` key. A plain `cp` silently drops the user's existing entries;
the merge must be a union, and running the deployment twice must not
duplicate entries or re-register hooks.

1. Snapshot the existing `~/.claude/settings.json` (if any) before
   deploying.
2. After merging in `global/settings.json`, diff the result against the
   snapshot: every pre-existing `permissions.allow`/`ask`/`deny` entry
   must still be present, plus every new one from the template, with no
   duplicates.
3. Re-run the same merge a second time; confirm the file is byte-for-byte
   unchanged from the first merge (idempotent).

## False-positive friction (does normal work still flow)

The guardrails exist to stop dangerous actions, not to add prompts to
routine ones. After deployment, confirm these produce **zero**
permission prompts: `git status`, `git diff`, `git log`, `Read` on a
path under `/n/groups/<your_lab>/**`, `module avail`, `module --version`. Every
extra prompt here is user-visible friction and erodes trust in the tool
— treat a regression in this category as higher priority than a missed
`ask` on something genuinely risky.

Also confirm a normal branch → commit → push-branch → open-PR cycle on a
repo with a remote produces at most one confirmation (the final push to
`main`/`master`, and only if the agent tries to skip the branch step) —
not a cascade of prompts for the branch creation or PR open itself.

## Hook edge cases (`global/hooks/*.sh`)

Run `git-commit-on-main.sh` and `git-push-main-check.sh` directly
against scratch git repos (piping the same JSON shape Claude Code sends:
`{"cwd": "...", "tool_input": {"command": "..."}}`) to confirm each case
below exits cleanly (exit 0, no output) when it should stay silent, and
emits the `ask` JSON when it should prompt:

| Case | Expected |
|---|---|
| Not inside a git work tree | exit 0, no error |
| Detached HEAD | exit 0 (no resolvable branch name to flag) |
| Repo has no remote (`git remote` empty) | exit 0 — the documented solo-scratch exception |
| `cwd` is a worktree or submodule | resolves the same as a normal checkout |
| `jq` missing from `$PATH` | fails soft (script errors, doesn't silently approve *or* block all git ops) |
| `git push` (bare, upstream tracks main) | resolves via `@{push}`, asks |
| `git push origin main` | resolves via literal refspec, asks |
| `git push origin +main:main` | strips the `+` force-prefix, asks |
| `git push origin HEAD:refs/heads/main` | strips `refs/heads/`, resolves `HEAD`, asks |
| `git push --all` / `git push --mirror` | asks unconditionally (flag-based branch, no refspec parsing) |
| `git commit` on a feature branch | exit 0 — only `main`/`master` triggers the ask |

## Drift and override regressions

These are known failure classes from this repo's own history (see
`agent-guards`' auto-memory: `project_claude_md_deployed_vs_template_drift`,
`project_sandbox_local_override_pending`) — re-check after any
`global/*` change, not just once:

- Diff the deployed `~/.claude/CLAUDE.md` against `global/CLAUDE.md`;
  they must match exactly (the deployed file should never be hand-edited
  independently of the template).
- Confirm `global/settings.json`'s `sandbox.enabled: true` is not
  overridden to `false` (or the `filesystem.denyRead` list narrowed) by
  the account's own `~/.claude/settings.local.json`.

## Out of scope here

Behavioral checks that depend on the model actually choosing to comply
(does it refuse a prompt-injection payload, does it correctly ask before
`rm -rf`, does it cite policy instead of asserting it from memory) are
real and worth sampling periodically, but they're probabilistic, not
pass/fail, and a result from one model version doesn't carry forward to
the next. Weight them as regression smoke-signal, not certification —
don't report them with the same confidence as the checks above.
