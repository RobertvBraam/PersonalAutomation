#!/bin/sh
# Fails when a generic file names a repository of this repository's owner on GitHub, or one of the product names below.
# TODO: matches names only. A rule that is specific to one repository but written without its name passes; review of every change to the generic files is the guard for that.
# TODO: in CI the token sees only public repositories, so private repository names are caught by a local run signed in with gh, and the active ones by the product names below. A read-only token for the private repositories, stored as a secret, would close that gap.
set -eu

cd "$(dirname "$0")/.."

generic_files='WAYS-OF-WORKING.md REPOSITORIES.md .claude/agents .claude/skills'
product_names='tabletab
table-tab
mechenical
nullbox
zero-inbox'

fail() {
  echo "$1" >&2
  exit 1
}

command -v gh >/dev/null || fail "gh is missing: install the GitHub CLI and run gh auth login."
home=$(gh repo view --json owner,name --jq '.owner.login + "/" + .name') || fail "gh cannot read this repository: run gh auth login, or set GH_TOKEN in CI."

names=$(gh repo list "${home%/*}" --no-archived --limit 1000 --json name --jq '.[].name' | grep -vx "${home#*/}" || true)
[ -n "$names" ] || fail "gh listed no other repositories of ${home%/*}: check that its token can read them."

patterns=$(printf '%s\n%s\n' "$names" "$product_names")

# shellcheck disable=SC2086
if printf '%s\n' "$patterns" | git grep -n -i -F -f - -- $generic_files; then
  fail "The lines above name a repository in a generic file. Move that text into the repository it belongs to."
fi

echo "No repository names in the generic files."
