#!/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
exe=$(stack "$@" exec -- which sqlite-review)
"$exe" start "$work/review.db"
first=$("$exe" approve "$work/review.db")
second=$("$exe" approve "$work/review.db")
[[ "$first" == 'Approved at Rev 1' && "$second" == "$first" ]]
printf '%s\n' "$second"
