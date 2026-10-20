#!/bin/bash
# PreToolUse hook (ask) for a `git push` that resolves to main/master.
#
# The static ask rules Bash(git push *main*)/Bash(git push *master*) in
# global/settings.json only match when the literal text "main"/"master"
# appears in the command. A bare `git push`, `git push origin HEAD`, or
# `git push --all` can still land on main/master without that text ever
# appearing, so the glob can't catch it — the actual destination branch is
# runtime state a glob can't see. This hook resolves it the same way
# git-commit-on-main.sh resolves "which branch is HEAD on": by asking git,
# not by re-parsing the command text more cleverly. It runs alongside, not
# instead of, the static rules. Deliberately "ask", never "deny" — same
# solo-scratch-repo exception as the commit hook.
set -u

INPUT=$(cat)
CWD=$(echo "$INPUT" | jq -r '.cwd // empty')
COMMAND=$(echo "$INPUT" | jq -r '.tool_input.command // empty')
[[ -z "$CWD" ]] && exit 0

cd "$CWD" 2>/dev/null || exit 0

git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0

# No remote => solo scratch repo, the documented exception. Let it through.
[[ -z "$(git remote)" ]] && exit 0

# --all/--mirror can touch every branch, main/master included. Enumerating
# cheaply isn't worth it: ask.
if [[ "$COMMAND" == *" --all"* || "$COMMAND" == *" --mirror"* ]]; then
  jq -n '{
    hookSpecificOutput: {
      hookEventName: "PreToolUse",
      permissionDecision: "ask",
      permissionDecisionReason: "This pushes --all/--mirror, which can update main/master along with every other branch. The repo default is branch -> commit -> push -> PR (see ~/.claude/CLAUDE.md). Confirm this is intentional."
    }
  }'
  exit 0
fi

# Pull the refspec argument(s) after `push` and an optional remote name, if
# any were given. Flags (anything starting with -) are skipped.
read -r -a WORDS <<< "$COMMAND"
DEST=""
SEEN_PUSH=0
REMOTE_SEEN=0
for ((i = 0; i < ${#WORDS[@]}; i++)); do
  w="${WORDS[$i]}"
  if [[ $SEEN_PUSH -eq 0 ]]; then
    [[ "$w" == "push" ]] && SEEN_PUSH=1
    continue
  fi
  [[ "$w" == -* ]] && continue
  if [[ $REMOTE_SEEN -eq 0 ]]; then
    REMOTE_SEEN=1
    continue
  fi
  DEST="$w"
  break
done

if [[ -n "$DEST" ]]; then
  # Explicit refspec given: take the destination side of src:dest, or the
  # whole thing if there's no colon. Strip a leading + (force marker).
  DEST="${DEST#+}"
  [[ "$DEST" == *:* ]] && DEST="${DEST#*:}"
  DEST="${DEST#refs/heads/}"
  [[ "$DEST" == "HEAD" ]] && DEST=$(git symbolic-ref --short HEAD 2>/dev/null)
else
  # Bare `git push` or `git push <remote>`: resolve the real push target.
  DEST=$(git rev-parse --abbrev-ref --symbolic-full-name '@{push}' 2>/dev/null)
  DEST="${DEST#*/}"
  [[ -z "$DEST" ]] && DEST=$(git symbolic-ref --short HEAD 2>/dev/null)
fi

[[ "$DEST" != "main" && "$DEST" != "master" ]] && exit 0

jq -n --arg branch "$DEST" '{
  hookSpecificOutput: {
    hookEventName: "PreToolUse",
    permissionDecision: "ask",
    permissionDecisionReason: ("This push resolves to \($branch) (via upstream/current-branch tracking rather than literal command text), which has a remote. The repo default is branch -> commit -> push -> PR (see ~/.claude/CLAUDE.md, \"Default to branch -> commit -> push the branch -> open a PR\"). Confirm this is an intentional exception, not an accidental skip of the branch step.")
  }
}'
