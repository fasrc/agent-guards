#!/bin/bash
# PreToolUse hook (ask) for a burst of `sbatch` submissions in a short window.
#
# This is NOT an attempt to re-enforce FASRC's per-user job ceiling (10,100
# queued+running jobs, https://docs.rc.fas.harvard.edu/kb/running-jobs/.md
# #Slurm_Global_Limits_and_Defaults) -- Slurm's own accounting limits already
# reject submissions past that, and a hook racing to duplicate it adds
# nothing. The actual gap is the pacing guidance in ~/.claude/CLAUDE.md
# ("pace sbatch submissions 0.5-1s apart; prefer a job array over a
# submission loop") -- nothing today enforces that, so a runaway loop could
# submit dozens of jobs in seconds, far under the real ceiling, before
# anyone notices. This hook is a session-scoped circuit breaker for that
# burst rate, not a ceiling check. Deliberately "ask", never "deny": a fast
# but legitimate burst (e.g. a deliberately-parallel small sweep) is
# plausible, and the user may want to confirm rather than be blocked.
set -u

INPUT=$(cat)
COMMAND=$(echo "$INPUT" | jq -r '.tool_input.command // empty')
[[ -z "$COMMAND" ]] && exit 0

read -r -a WORDS <<< "$COMMAND"
[[ "${WORDS[0]:-}" != "sbatch" ]] && exit 0

WINDOW=60
THRESHOLD=5
STATE_FILE="/tmp/claude-sbatch-burst.$UID"
LOCK_FILE="$STATE_FILE.lock"
NOW=$(date +%s)

exec 9>"$LOCK_FILE"
flock -w 2 9 || exit 0

echo "$NOW" >> "$STATE_FILE"
CUTOFF=$((NOW - WINDOW))
awk -v cutoff="$CUTOFF" '$1 >= cutoff' "$STATE_FILE" > "$STATE_FILE.tmp" 2>/dev/null \
  && mv "$STATE_FILE.tmp" "$STATE_FILE"
COUNT=$(wc -l < "$STATE_FILE" 2>/dev/null || echo 0)

if [ "$COUNT" -ge "$THRESHOLD" ]; then
  jq -n --arg count "$COUNT" --arg window "$WINDOW" '{
    hookSpecificOutput: {
      hookEventName: "PreToolUse",
      permissionDecision: "ask",
      permissionDecisionReason: ("This is the \($count)th sbatch submission within \($window)s in this session. The repo default is to pace submissions 0.5-1s apart and prefer a job array over a submission loop (see ~/.claude/CLAUDE.md). Confirm this rapid-fire submission is intentional, not a runaway loop -- this is a session-local sanity check, separate from FASRC'\''s own 10,100-job per-user ceiling, which Slurm enforces independently.")
    }
  }'
fi

exit 0
