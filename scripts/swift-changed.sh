#!/bin/sh
# Says whether anything the macOS jobs in CI look at differs between two
# commits: prints swift=true or swift=false.
#
# scripts/ counts as a whole, because the jobs are run by scripts in it and
# some of it is Swift. A path missing from this list is a change nobody tests,
# so when in doubt, add it.
set -eu
cd "$(dirname "$0")/.."

# On a line of its own so that a git that fails stops the script, instead of
# reading as a change that touched nothing.
changed=$(git diff --name-only --no-renames "$1" "$2")

if printf '%s\n' "$changed" |
    grep -qE '^(App/|scripts/|\.swift-format$|\.github/workflows/ci\.yml$)'; then
    echo swift=true
else
    echo swift=false
fi
