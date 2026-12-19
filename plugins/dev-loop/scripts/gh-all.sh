#!/usr/bin/env bash
# Prints every entry of a GitHub REST list, asking for each page by number
# (`page=<n>`) rather than with `gh api --paginate`. In a cloud session
# `--paginate` breaks on the second page: GitHub's `Link` header points it at
# `repositories/<id>/...`, which the agent proxy refuses (HTTP 403), so gh
# prints the first page and exits with that error.
#
# Usage: gh-all.sh <path> [<filter>]
#   <path>    a REST path that answers with a list, as gh api takes it, e.g.
#             repos/<owner>/<repo>/issues/12/comments. Its query may
#             carry anything but per_page and page, which this script sets.
#   <filter>  a jq filter over one page's list, as gh api --jq takes it.
#             Default: .[] (each entry as one line of JSON).
#
# Reads pages of 100 until one holds fewer. Exit 0: every page was read. 2:
# usage error. Anything else: the first request that failed, with gh's error.
set -euo pipefail

PER_PAGE=100

if [[ $# -lt 1 || $# -gt 2 ]]; then
  echo "Usage: $0 <path> [<filter>]" >&2
  exit 2
fi
path="$1"
filter="${2:-.[]}"
if [[ "$path" =~ [?\&](per_)?page= ]]; then
  echo "gh-all: leave per_page and page out of the path, this script sets them: $path" >&2
  exit 2
fi
if [[ "$path" == *\?* ]]; then separator='&'; else separator='?'; fi

for ((page = 1; ; page++)); do
  # The page's length comes first, so the one request both prints the page and
  # says whether another one follows.
  out="$(gh api "$path${separator}per_page=$PER_PAGE&page=$page" --jq "(if type == \"array\" then length else error(\"gh-all: the path does not answer with a list\") end), ($filter)")"
  count="${out%%$'\n'*}"
  if [[ "$out" == *$'\n'* ]]; then printf '%s\n' "${out#*$'\n'}"; fi
  if ((count < PER_PAGE)); then exit 0; fi
done
