#!/bin/sh
# Formats every Swift file in the repo, or with --check says which ones are not
# formatted and changes nothing. Name files to format only those.
#
# swift-format comes with the Swift toolchain, so there is nothing to install
# and App/Package.swift still declares no dependency. The rules are in
# .swift-format.
set -eu
cd "$(dirname "$0")/.."

if [ "${1:-}" = --check ]; then
    shift
    set -- lint --strict "$@"
    paths=$(($# - 2))
else
    set -- format --in-place "$@"
    paths=$(($# - 2))
fi

if [ "$paths" -eq 0 ]; then
    set -- "$@" App/Package.swift App/Sources App/Tests scripts
fi

exec swift format "$@" --recursive --parallel
