#!/bin/bash
# Show Lustre quota usage for every group the current user is in.
# Run this BEFORE any sustained write to /n/holylfs* — quota errors
# come back as cryptic write failures, not clear messages.
#
# Usage: scripts/check_quota.sh [filesystem]
#   filesystem defaults to /n/holylfs06; override for other tiers.

set -u

FS="${1:-/n/holylfs06}"

if ! command -v lfs >/dev/null 2>&1; then
    echo "lfs command not found — likely not on a Cannon node with Lustre mounted."
    exit 1
fi

# `id -Gn` lists supplementary groups by name. Avoid the variable
# name `GROUPS` because bash auto-populates it as an array of numeric
# GIDs and that shadows our assignment.
MY_GROUPS=$(id -Gn)

echo "Lustre quotas for $USER on $FS"
echo "------------------------------------------------------------------------------"
printf "%-24s %12s %12s %12s %8s\n" "group" "used" "soft" "hard" "pct"
printf "%-24s %12s %12s %12s %8s\n" "-----" "----" "----" "----" "---"

for g in $MY_GROUPS; do
    # Capture lfs quota output; skip groups that don't have a quota on this FS
    out=$(lfs quota -gh "$g" "$FS" 2>/dev/null) || continue

    # The interesting lines look like:   /fs/path  used  quota  limit  ...
    # Parse the kbytes row (the second non-header line).
    line=$(echo "$out" | awk -v fs="$FS" '$1 ~ fs {print; exit}')
    [[ -z "$line" ]] && continue

    used=$(echo "$line"  | awk '{print $2}')
    soft=$(echo "$line"  | awk '{print $3}')
    hard=$(echo "$line"  | awk '{print $4}')

    # Convert "9.2T" / "400T" style to bytes for the percent computation
    to_bytes() {
        local s="$1"
        local n="${s%[KMGTP]*}"
        local u="${s: -1}"
        case "$u" in
            P) awk "BEGIN{print $n * 1024^5}";;
            T) awk "BEGIN{print $n * 1024^4}";;
            G) awk "BEGIN{print $n * 1024^3}";;
            M) awk "BEGIN{print $n * 1024^2}";;
            K) awk "BEGIN{print $n * 1024}";;
            *) echo "$s";;
        esac
    }
    used_b=$(to_bytes "$used")
    hard_b=$(to_bytes "$hard")
    # Compute pct entirely in awk to sidestep bc's lack of e-notation
    pct=$(awk -v u="$used_b" -v h="$hard_b" \
        'BEGIN{ if (h+0 > 0) printf "%.1f%%", 100*u/h; else print "—" }')
    printf "%-24s %12s %12s %12s %8s\n" "$g" "$used" "$soft" "$hard" "$pct"
done

echo
echo "tip: pct >90% → consider /n/netscratch/<group>/ for new outputs (50 TiB,"
echo "     90-day sliding purge, fast). Touch files to reset the purge clock."
