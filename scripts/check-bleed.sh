#!/bin/sh
# Fails when a generic file names a repository from REPOSITORIES.md, or one of the product names below.
# TODO: matches names only. A rule that is specific to one repository but written without its name passes; review of every change to the generic files is the guard for that.
set -eu

cd "$(dirname "$0")/.."

generic_files='WAYS-OF-WORKING.md .claude/agents .claude/skills'
product_names='tabletab
mymechenicalme
nullbox'

fail() {
  echo "$1" >&2
  exit 1
}

[ -f REPOSITORIES.md ] || fail "REPOSITORIES.md is missing: run this from a checkout of the home repository."

names=$(tr -d '\r' < REPOSITORIES.md | sed -n 's/^- \*\*\([^*]*\)\*\*.*/\1/p' | grep -vx 'PersonalAutomation' || true)
[ -n "$names" ] || fail "No repository names found in REPOSITORIES.md: each entry must start with '- **name**'."

patterns=$(printf '%s\n%s\n' "$names" "$product_names")

# shellcheck disable=SC2086
if printf '%s\n' "$patterns" | git grep -n -i -F -f - -- $generic_files; then
  fail "The lines above name a repository in a generic file. Move that text into the repository it belongs to."
fi

echo "No repository names in the generic files."
