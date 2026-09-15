#!/bin/bash
# Show FASRC quota usage for the home directory and every group the
# current user is in, using the documented `quota` wrapper command
# (https://docs.rc.fas.harvard.edu/kb/checking-quota-and-usage/), which
# covers home, /n/holylabs, /n/netscratch, and any paid tier a lab has
# purchased, on both Cannon and FASSE. Run this BEFORE any sustained
# write — quota errors come back as cryptic write failures, not clear
# messages.
#
# Usage: scripts/check_quota.sh [extra_filesystem ...]
#   With no args, checks $HOME plus each group's quota on
#   /n/holylabs and /n/netscratch. Pass one or more additional
#   filesystem paths (e.g. a lab's paid /n/lab_storage/pi_lab
#   allocation, if it has one) to also check group quota there.

set -u

if ! command -v quota >/dev/null 2>&1; then
    echo "quota command not found — likely not on a Cannon/FASSE login or compute node."
    exit 1
fi

# `id -Gn` lists supplementary groups by name. Avoid the variable
# name `GROUPS` because bash auto-populates it as an array of numeric
# GIDs and that shadows our assignment.
MY_GROUPS=$(id -Gn)

echo "== Home directory =="
quota "$HOME" 2>&1
echo

echo "== Per-group quotas (holylabs, netscratch) =="
for g in $MY_GROUPS; do
    for fs in /n/holylabs /n/netscratch; do
        out=$(quota -g "$g" "$fs" 2>/dev/null) || continue
        [[ -z "$out" ]] && continue
        echo "--- group=$g fs=$fs ---"
        echo "$out"
    done
done

if [[ $# -gt 0 ]]; then
    echo
    echo "== Additional filesystems requested =="
    for fs in "$@"; do
        for g in $MY_GROUPS; do
            out=$(quota -g "$g" "$fs" 2>/dev/null) || continue
            [[ -z "$out" ]] && continue
            echo "--- group=$g fs=$fs ---"
            echo "$out"
        done
    done
fi

echo
echo "tip: near-capacity group quota → default new outputs to"
echo "     /n/netscratch/<group>/ (90-day sliding purge, fast). To keep files"
echo "     past 90 days, migrate them to a permanent tier — do NOT touch files"
echo "     to reset the purge clock (FASRC policy treats that as filesystem"
echo "     abuse)."
echo "For verbose detail on any tier: quota -v <path> (e.g. quota -v /n/holylabs)."
