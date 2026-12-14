#!/bin/sh
# ---------------------------------------------------------------
# File:     strip-signature.sh
# Purpose:  Git clean filter for *.ps1. Removes the Authenticode signature block that
#           sign-scripts.ps1 appends, so commits store the unsigned script. The working copy keeps
#           its signature. Byte-exact: uses grep and head, not sed or awk, because the Git for
#           Windows builds of those tools drop carriage returns.
# Project:  windows-setup
# Author:   SGT7 LLC
#
# Installed by bootstrap.cmd:  git config filter.signature.clean "sh <repo>/scripts/strip-signature.sh"
# ---------------------------------------------------------------

tmp=$(mktemp) || exit 1
cat > "$tmp"

# Byte offset of the marker line, if the file is signed
off=$(grep -a -b -m1 '^# SIG # Begin signature block' "$tmp" | cut -d: -f1)

if [ -n "$off" ] && [ "$off" -ge 2 ]; then
    # Signing appends CRLF before the block; that CRLF is removed too
    head -c $((off - 2)) "$tmp"
else
    cat "$tmp"
fi

rm -f "$tmp"
