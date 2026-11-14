#!/bin/bash
# PreToolUse hook (ask) for `git commit` on a repo's main/master branch.
#
# global/CLAUDE.md's "branch -> commit -> push -> PR" default is a
# permissions.ask glob (Bash(git push *main*)) for the push step — ask,
# not deny, because an approval gate must stay approvable; see the
# Security-Rules/Approval-Gates mapping in the root CLAUDE.md — but
# the written exception — "a solo scratch repo with no remote or
# collaborators" — can't be expressed as a static glob, so the commit
# step itself isn't covered there. This hook fills that gap: it asks
# (never denies) before a commit lands directly on main/master, and
# only when the repo actually has a remote, so the exception stays
# real rather than silently blocked. Deliberately "ask": a hook
# can't tell intent from context, and the user may have explicitly
# authorized a direct commit.
set -u

INPUT=$(cat)
CWD=$(echo "$INPUT" | jq -r '.cwd // empty')
[[ -z "$CWD" ]] && exit 0

cd "$CWD" 2>/dev/null || exit 0

git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0

BRANCH=$(git symbolic-ref --short HEAD 2>/dev/null)
[[ "$BRANCH" != "main" && "$BRANCH" != "master" ]] && exit 0

# No remote => solo scratch repo, the documented exception. Let it through.
[[ -z "$(git remote)" ]] && exit 0

jq -n --arg branch "$BRANCH" '{
  hookSpecificOutput: {
    hookEventName: "PreToolUse",
    permissionDecision: "ask",
    permissionDecisionReason: ("This commits directly to \($branch), which has a remote. The repo default is branch -> commit -> push -> PR (see ~/.claude/CLAUDE.md, \"Default to branch -> commit -> push the branch -> open a PR\"). Confirm this is an intentional exception, not an accidental skip of the branch step.")
  }
}'
