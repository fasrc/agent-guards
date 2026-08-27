#!/bin/bash
# Tally Claude Code users across Cannon home partitions.
#
# Scans /n/home??/*/ for a .claude/ directory. Does NOT read contents.
# Many homedirs are mode 700 or group-restricted; those come back
# "unreadable" and are counted separately so the claude-adoption number
# is honest.
#
# Usage: ./tally_claude_users.sh [--list]
#   --list   also print the known claude usernames on each partition

set -u

LIST=0
[[ "${1-}" == "--list" ]] && LIST=1

shopt -s nullglob
HOME_PARTS=( /n/home?? )
shopt -u nullglob

GT_USERS=0
GT_CLAUDE=0
GT_NO=0
GT_UNREAD=0

printf "%-10s %8s %8s %8s %8s %8s\n" \
    "partition" "users" "claude" "no" "unread" "claude%"
printf "%-10s %8s %8s %8s %8s %8s\n" \
    "---------" "-----" "------" "----" "------" "-------"

for PART in "${HOME_PARTS[@]}"; do
    USERS=()
    for d in "$PART"/*/; do
        u=$(basename "$d")
        case "$u" in lost+found|tmp|.*) continue ;; esac
        USERS+=( "$u" )
    done
    n_users=${#USERS[@]}

    CLAUDE=()
    n_claude=0
    n_no=0
    n_unread=0

    for u in "${USERS[@]}"; do
        HOMEDIR="$PART/$u"
        # Three outcomes we care about:
        #   1. .claude exists and is a dir                → claude user
        #   2. we have x on homedir, no .claude           → known-absent
        #   3. we lack x on homedir (mode 700, etc.)      → unreadable
        #
        # `test -d $HOMEDIR/.claude` requires x on $HOMEDIR to stat the
        # named entry; on a mode-700 homedir it returns false whether or
        # not .claude actually exists, so we must first gate on -x.
        if [[ -x "$HOMEDIR" ]]; then
            if [[ -d "$HOMEDIR/.claude" ]]; then
                CLAUDE+=( "$u" )
                n_claude=$((n_claude + 1))
            else
                n_no=$((n_no + 1))
            fi
        else
            n_unread=$((n_unread + 1))
        fi
    done

    denom=$(( n_users - n_unread ))
    if (( denom > 0 )); then
        pct=$(awk "BEGIN{printf \"%.1f%%\", 100*$n_claude/$denom}")
    else
        pct="—"
    fi

    printf "%-10s %8d %8d %8d %8d %8s\n" \
        "$(basename "$PART")" "$n_users" "$n_claude" "$n_no" "$n_unread" "$pct"

    if (( LIST && n_claude > 0 )); then
        printf "   users:"
        printf " %s" "${CLAUDE[@]}"
        printf "\n"
    fi

    GT_USERS=$((GT_USERS + n_users))
    GT_CLAUDE=$((GT_CLAUDE + n_claude))
    GT_NO=$((GT_NO + n_no))
    GT_UNREAD=$((GT_UNREAD + n_unread))
done

printf "%-10s %8s %8s %8s %8s %8s\n" \
    "---------" "-----" "------" "----" "------" "-------"
denom=$(( GT_USERS - GT_UNREAD ))
if (( denom > 0 )); then
    pct_total=$(awk "BEGIN{printf \"%.1f%%\", 100*$GT_CLAUDE/$denom}")
else
    pct_total="—"
fi
printf "%-10s %8d %8d %8d %8d %8s\n" \
    "TOTAL" "$GT_USERS" "$GT_CLAUDE" "$GT_NO" "$GT_UNREAD" "$pct_total"

echo
echo "Notes:"
echo "  claude% is computed against the readable population (users - unread)."
echo "  Unreadable homedirs (mode 700 etc.) are a lower bound: some of those"
echo "  users probably also have ~/.claude but we can't see it."
