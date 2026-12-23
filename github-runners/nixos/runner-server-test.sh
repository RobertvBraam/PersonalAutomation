#!/usr/bin/env bash
set -euo pipefail

# Tests which runners the dispatcher of runner-server.sh starts and stops. Each
# test sets up a server, runs one round and looks at what became of it. GitHub,
# Docker and systemd are stand-ins that read and write files, so it runs
# anywhere with bash and coreutils (CLAUDE.md, "Commands").

script="$(cd "$(dirname "$0")" && pwd)/runner-server.sh"
failures=0

fail() {
  echo "ERROR: $*" >&2
  exit 1
}

stand_in() {
  cat >"$server/bin/$1"
  chmod +x "$server/bin/$1"
}

# A server with two repositories, no runner up, no waiting job and an empty disk.
new_server() {
  server="$(mktemp --directory)"
  mkdir -p "$server"/{bin,state,job,waiting,run,home}
  local name kind
  for name in blue green; do
    for kind in "" -light-1 -light-2; do
      echo "github-runner-$name$kind.service owner/$name $name${kind:+-light} runner-$name $server/home 10" >>"$server/runners"
      echo inactive >"$server/state/github-runner-$name$kind"
    done
    : >"$server/waiting/$name"
  done
  echo 60 >"$server/free"
  : >"$server/calls"
  stand_in systemctl <<'END'
#!/bin/sh
for last; do :; done
state="$SERVER/state/${last%.service}"
case "$1" in
  is-active) [ "$2" = --quiet ] || cat "$state"; grep -q '^active$' "$state" ;;
  start) echo active >"$state" ;;
  stop) echo inactive >"$state" ;;
esac
END
  stand_in docker <<'END'
#!/bin/sh
echo "docker $*" >>"$SERVER/calls"
[ "$1" = top ] && [ -e "$SERVER/job/$2" ] && echo Runner.Worker
END
  stand_in gh <<'END'
#!/bin/sh
echo "gh $*" >>"$SERVER/calls"
name="$(echo "$*" | sed 's|.*repos/owner/\([a-z]*\)/.*|\1|')"
case "$*" in
  *DELETE*) [ ! -e "$SERVER/busy" ] || { echo "the runner is running a job"; exit 1; } ;;
  *status=queued*) [ ! -s "$SERVER/waiting/$name" ] || echo 1 ;;
  */jobs*) cat "$SERVER/waiting/$name" ;;
esac
END
  stand_in df <<'END'
#!/bin/sh
printf 'Avail\n %sGB\n' "$(cat "$SERVER/free")"
END
  stand_in du <<'END'
#!/bin/sh
cat "$SERVER/written" 2>/dev/null || echo 0GB
END
  stand_in id <<'END'
#!/bin/sh
echo 1000
END
  stand_in systemd-notify <<'END'
#!/bin/sh
kill "$PPID"
END
}

# Makes jobs wait in a repository: one label per argument after its name.
jobs_wait() {
  local name="$1"
  shift
  printf '%s\n' "$@" >"$server/waiting/$name"
}

runs_a_job() {
  echo active >"$server/state/github-runner-$1"
  touch "$server/job/github-runner-$1"
}

is_up_without_a_job_since() {
  echo active >"$server/state/github-runner-$1"
  echo "7 owner/blue runner-blue" >"$server/run/github-runner-$1"
  touch --date="$2" "$server/run/github-runner-$1"
}

one_round() {
  output="$(env PATH="$server/bin:$PATH" SERVER="$server" RUNNER_LIST="$server/runners" RUNTIME_DIRECTORY="$server/run" MAX_JOBS=2 LOOK_EVERY_SECONDS=1 bash "$script" dispatch 2>&1)" || true
}

runners_up() {
  grep --files-with-matches --line-regexp active "$server"/state/* | sed 's|.*/github-runner-||' | paste --serial --delimiters=' '
}

# Compares what a test got with what it expects, under the test's title.
expect() {
  if [ "$2" = "$3" ]; then
    echo "ok      $1"
  else
    echo "FAILED  $1: expected '$2', got '$3'. Output: $output"
    failures=$((failures + 1))
  fi
  rm -rf "$server"
}

new_server
one_round
expect "without a waiting job no runner starts" "" "$(runners_up)"

new_server
jobs_wait blue blue blue-light blue-light
jobs_wait green green
runs_a_job blue
runs_a_job green
one_round
expect "with every place taken GitHub is not asked" "blue green 0" "$(runners_up) $(grep --count '^gh' "$server/calls" || true)"

new_server
jobs_wait blue blue blue-light blue-light
one_round
expect "a repository that is alone gets every place, and no more than that" "blue blue-light-1" "$(runners_up)"

new_server
jobs_wait blue blue-light blue-light blue-light
one_round
expect "two light jobs of one repository run side by side" "blue-light-1 blue-light-2" "$(runners_up)"

new_server
jobs_wait blue blue blue blue
one_round
expect "two full jobs of one repository never run at the same time" "blue" "$(runners_up)"

new_server
jobs_wait blue blue blue-light blue-light
jobs_wait green green-light
one_round
expect "two repositories with waiting jobs get a place each" "blue green-light-1" "$(runners_up)"

new_server
jobs_wait blue blue-light blue-light blue-light blue-light
jobs_wait green green
runs_a_job blue
one_round
expect "a repository without a runner goes before one with a long queue" "blue green" "$(runners_up)"

new_server
jobs_wait blue blue-light
is_up_without_a_job_since blue-light-1 now
one_round
expect "a runner that is about to take the waiting job is not joined by a second" "blue-light-1" "$(runners_up)"

new_server
jobs_wait blue ubuntu-latest
one_round
expect "a job for another machine starts no runner" "" "$(runners_up)"

new_server
jobs_wait blue blue
echo failed >"$server/state/github-runner-blue"
one_round
expect "a runner that failed does not start again by itself" "" "$(runners_up)"

new_server
is_up_without_a_job_since blue "5 minutes ago"
one_round
expect "a runner that got no job gives its place back" "" "$(runners_up)"

new_server
is_up_without_a_job_since blue "5 minutes ago"
touch "$server/busy"
one_round
expect "a runner that GitHub calls busy is never stopped" "blue" "$(runners_up)"

new_server
jobs_wait blue blue-light
runs_a_job green
echo 19 >"$server/free"
one_round
expect "a job waits when the disk cannot hold it next to the running one" "green waits" "$(runners_up) $(grep --only-matching 'waits' <<<"$output")"

new_server
jobs_wait blue blue-light
runs_a_job green
echo 12 >"$server/free"
echo 9GB >"$server/written"
one_round
expect "what the running job has written already needs no room again" "blue-light-1 green" "$(runners_up)"

new_server
jobs_wait blue blue-light
echo 9 >"$server/free"
one_round
expect "a full disk with nothing running is an error" "ERROR" "$(runners_up)$(grep --only-matching '^ERROR' <<<"$output")"

new_server
jobs_wait blue blue-light
runs_a_job green
echo 1 >"$server/free"
one_round
expect "no image or cache is ever removed to make room" "0" "$(grep --count --extended-regexp 'prune| rm ' "$server/calls" || true)"

[ "$failures" -eq 0 ] || fail "$failures tests failed."
