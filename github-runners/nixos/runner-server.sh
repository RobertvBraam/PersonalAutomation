#!/usr/bin/env bash
set -euo pipefail

# Runs GitHub Actions jobs for the repositories listed in configuration.nix.
# Each repository has an unprivileged user with a Docker daemon of its own, and
# so one set of images and caches. Its runners share that daemon, and each takes
# one job in a fresh container on it.
#
#   dispatch  all day: start a runner when a job waits for it and fewer than
#             MAX_JOBS runners are up
#   slot      one runner: register it with GitHub for one job and run it
#   tidy      after a runner ended: remove what its job left behind
#   check     every hour: let the runners that failed try again and report that
#             this machine is alive
#   maintain  every night: let the running jobs finish, remove everything jobs
#             left behind and reboot into the newest system
#   report    after a unit failed: send its last lines to SigNoz
#
# The units in configuration.nix run this and provide the variables and the
# tools on PATH. Nothing from a repository runs outside a runner container, the
# long-lived token never enters one, and no mode stops a runner that is running
# a job.

export GH_TOKEN="${RUNNER_ACCESS_TOKEN:-}"
DISPATCHER=runner-server-dispatch.service
declare -a units
declare -A refusals repository_of label_of user_of home_of job_gb_of
declare -A runners_up jobs_waiting served_at

fail() {
  echo "ERROR: $*" >&2
  exit 1
}

# Reads the runners from RUNNER_LIST, one per line: the unit, its repository,
# its label, its user, that user's home, and what a job writes at most, in GB.
read_runners() {
  local unit repo label user home job_gb
  while read -r unit repo label user home job_gb; do
    units+=("$unit")
    repository_of[$unit]="$repo"
    label_of[$unit]="$label"
    user_of[$unit]="$user"
    home_of[$unit]="$home"
    job_gb_of[$unit]="$job_gb"
  done <"$RUNNER_LIST"
}

# Calls GitHub and sets `reply` to the answer, trying three times: one failed
# call would otherwise take a runner down until the next hourly check.
github() {
  local attempt
  for attempt in 1 2 3; do
    if reply="$(timeout 30 gh api "$@" 2>&1)"; then
      return 0
    fi
    sleep $((attempt * 5))
  done
  return 1
}

# Points the docker client at the daemon of a runner's user.
use_daemon_of() {
  local uid
  uid="$(id -u "$1")" || fail "the user $1 does not exist."
  socket="/run/user/$uid/docker.sock"
  export DOCKER_HOST="unix://$socket"
}

# Removes the containers with the given ids, with the unnamed volumes that came
# with them.
remove_containers() {
  [ "$#" -eq 0 ] || docker rm --force --volumes "$@" >/dev/null
}

# Removes every container, image and volume of the daemon the docker client
# points at.
empty_daemon() {
  local containers
  mapfile -t containers < <(docker ps --all --quiet)
  remove_containers "${containers[@]}"
  docker system prune --all --volumes --force >/dev/null
  docker volume prune --all --force >/dev/null
}

wait_for_daemon() {
  local deadline=$((SECONDS + 120))
  until docker info >/dev/null 2>&1; do
    [ "$SECONDS" -lt "$deadline" ] || fail "the Docker daemon of $RUNNER_USER did not answer within two minutes. Look at it with: systemctl --user --machine=$RUNNER_USER@.host status docker"
    sleep 2
  done
}

# Downloads the runner image when the daemon does not have it, which is the
# first job after every night. Before the registration, so GitHub never lists a
# runner that is still downloading.
pull_image() {
  docker image inspect "$RUNNER_IMAGE" >/dev/null 2>&1 || docker pull --quiet "$RUNNER_IMAGE" >/dev/null || fail "could not download $RUNNER_IMAGE. Check the tag (runnerImage in configuration.nix) and that this machine reaches Docker Hub."
}

# Removes the registration a run that died left under this runner's name.
# After a finished job GitHub removes it by itself.
forget_registration() {
  github "repos/$REPOSITORY/actions/runners?name=$RUNNER_NAME" --jq ".runners[] | select(.name == \"$RUNNER_NAME\") | .id" || fail "could not list the runners of $REPOSITORY: $reply. Check that the runner token is valid and has Administration: Read and write on that repository."
  [ -n "$reply" ] || return 0
  github -X DELETE "repos/$REPOSITORY/actions/runners/$reply" || fail "could not remove the old registration of $RUNNER_NAME: $reply"
}

# Registers this runner for one job. The answer is the only credential the
# container gets: it lets this one runner take one job, and nothing else.
register() {
  github -X POST "repos/$REPOSITORY/actions/runners/generate-jitconfig" -f "name=$RUNNER_NAME" -F runner_group_id=1 -f "work_folder=$1" -f "labels[]=$RUNNER_LABEL" --jq '[.runner.id, .encoded_jit_config] | @tsv' || fail "GitHub did not register $RUNNER_NAME for $REPOSITORY: $reply. Check that the runner token is valid and has Administration: Read and write on that repository."
  read -r runner_id JITCONFIG <<<"$reply"
  export JITCONFIG
}

# Removes what this runner's job left: its container, its workspace, and for a
# runner that hands its jobs the daemon, every container a job started and every
# image a newer build replaced. The containers of the other runners stay, and so
# do the caches.
tidy() {
  local containers
  use_daemon_of "$RUNNER_USER"
  mapfile -t containers < <(docker ps --all --quiet --filter "name=^$RUNNER_NAME\$")
  remove_containers "${containers[@]}"
  docker volume rm --force "work-$RUNNER_NAME" >/dev/null
  [ "$RUNNER_KIND" = full ] || return 0
  mapfile -t containers < <(docker ps --all --format '{{.Names}}' | grep --invert-match '^github-runner-')
  remove_containers "${containers[@]}"
  docker image prune --force >/dev/null
}

# Sets `access` to what a job may use of the daemon its container runs on. A full
# runner hands it over, and shares its network: only then does a job reach on
# 127.0.0.1 a port that a container it started publishes. A light one keeps the
# daemon to itself and has a network of its own, so its job runs beside the full one.
set_access() {
  case "$RUNNER_KIND" in
    full) access=(--network host --volume "$socket:/var/run/docker.sock") ;;
    light) access=(--network bridge) ;;
    *) fail "a runner is full or light, not $RUNNER_KIND." ;;
  esac
}

# The container ends with its job. tidy runs first here as well as afterwards,
# because a power cut skips it. RUNNER_MANUALLY_TRAP_SIG makes the runner end on
# a stop signal: without it the first process of the container ignores the
# signal, and stopping the unit hangs until systemd kills it.
run_one_job() {
  local volume access mounts=(--volume "work-$RUNNER_NAME:/_work")
  rm --force "$RUNTIME_DIRECTORY/$RUNNER_NAME"
  use_daemon_of "$RUNNER_USER"
  wait_for_daemon
  tidy
  pull_image
  forget_registration
  register "/_work/$RUNNER_NAME"
  echo "$runner_id $REPOSITORY $RUNNER_USER" >"$RUNTIME_DIRECTORY/$RUNNER_NAME"
  for volume in $RUNNER_VOLUMES; do
    mounts+=(--volume "$volume")
  done
  set_access
  unset GH_TOKEN RUNNER_ACCESS_TOKEN
  # shellcheck disable=SC2016
  exec docker run --rm --name "$RUNNER_NAME" "${access[@]}" "${mounts[@]}" --env JITCONFIG --env RUNNER_ALLOW_RUNASROOT=1 --env RUNNER_MANUALLY_TRAP_SIG=1 --entrypoint /bin/sh "$RUNNER_IMAGE" -c 'exec /actions-runner/run.sh --jitconfig "$JITCONFIG"'
}

# Sends one span to SigNoz. No alert rule reads these spans yet: see the TODO
# at otlpEndpoint in configuration.nix.
send_span() {
  local now trace span
  now="$(date +%s%N)"
  trace="$(od --address-radix=n --read-bytes=16 --format=x1 /dev/urandom | tr -d ' \n')"
  span="$(od --address-radix=n --read-bytes=8 --format=x1 /dev/urandom | tr -d ' \n')"
  jq --null-input --arg unit "$1" --arg result "$2" --arg message "$3" --arg host "$HOSTNAME" --arg now "$now" --arg trace "$trace" --arg span "$span" '
    def text($key; $value): {key: $key, value: {stringValue: $value}};
    {resourceSpans: [{
      resource: {attributes: [text("service.name"; "github-runner-server")]},
      scopeSpans: [{
        scope: {name: "github-runner-server"},
        spans: [{
          traceId: $trace, spanId: $span, name: "runner_server.run", kind: 1, flags: 257,
          startTimeUnixNano: $now, endTimeUnixNano: $now,
          status: {code: (if $result == "failed" then 2 else 1 end)},
          attributes: [
            text("runner_server.unit"; $unit),
            text("runner_server.result"; $result),
            text("runner_server.host"; $host),
            text("runner_server.message"; $message)
          ]
        }]
      }]
    }]}' | curl --fail --silent --show-error --retry 3 --retry-delay 5 --max-time 20 --header 'Content-Type: application/json' --data @- "$OTLP_ENDPOINT/v1/traces" >/dev/null || fail "could not send the span of $1 to $OTLP_ENDPOINT."
}

report_failure() {
  send_span "$1" failed "$(journalctl --unit "$1.service" --lines 15 --output cat --no-pager 2>&1 | tail --bytes 2000)"
}

# A runner is up from its start until everything its job left is removed.
is_up() {
  case "$(systemctl is-active "$1" || true)" in
    active | activating | deactivating) return 0 ;;
  esac
  return 1
}

has_job() {
  use_daemon_of "${user_of[$1]}"
  docker top "${1%.service}" 2>/dev/null | grep --quiet Runner.Worker
}

# Jobs that wait for the same label of the same repository.
queue_of() {
  echo "${repository_of[$1]}:${label_of[$1]}"
}

# Sets `waiting` to the labels of the jobs of a repository that wait for a
# runner, one job per line, the oldest runs first. It looks at ten runs, because
# each one costs a call.
list_waiting_jobs() {
  local status run runs=() answer=()
  waiting=""
  for status in in_progress queued; do
    github "repos/$1/actions/runs?status=$status&per_page=100" --jq '.workflow_runs | reverse | .[].id' || fail "could not list the workflow runs of $1: $reply. Check that the runner token is valid and has Actions: Read on that repository."
    mapfile -t answer <<<"$reply"
    runs+=("${answer[@]}")
  done
  for run in "${runs[@]:0:10}"; do
    [ -n "$run" ] || continue
    github "repos/$1/actions/runs/$run/jobs?per_page=100" --jq '.jobs[] | select(.status == "queued") | .labels | join(",")' || fail "could not list the jobs of run $run of $1: $reply. Check that the runner token has Actions: Read on that repository."
    waiting+="$reply"$'\n'
  done
}

# Counts the runners that are up, in `up` and per repository. One that has no
# job yet is about to take a waiting one, so it takes one off its queue.
count_runners() {
  local unit repo queue
  up=0
  runners_up=()
  jobs_waiting=()
  for unit in "${units[@]}"; do
    is_up "$unit" || continue
    repo="${repository_of[$unit]}"
    queue="$(queue_of "$unit")"
    up=$((up + 1))
    runners_up[$repo]=$((${runners_up[$repo]:-0} + 1))
    if systemctl is-active --quiet "$unit" && ! has_job "$unit"; then
      jobs_waiting[$queue]=$((${jobs_waiting[$queue]:-0} - 1))
    fi
  done
}

# Adds the jobs that wait at GitHub to jobs_waiting, asking once per repository.
count_waiting_jobs() {
  local unit repo queue
  local -A waiting_in=() counted=()
  for unit in "${units[@]}"; do
    repo="${repository_of[$unit]}"
    queue="$(queue_of "$unit")"
    [ -z "${counted[$queue]:-}" ] || continue
    counted[$queue]=yes
    if [ -z "${waiting_in[$repo]+asked}" ]; then
      list_waiting_jobs "$repo"
      waiting_in[$repo]="$waiting"
    fi
    jobs_waiting[$queue]=$((${jobs_waiting[$queue]:-0} + $(grep --count --line-regexp --fixed-strings "${label_of[$unit]}" <<<"${waiting_in[$repo]}" || true)))
  done
}

# Whether the first runner starts before the second: its repository has fewer
# runners up, or as many and its queue was served longer ago.
goes_before() {
  local first="${runners_up[${repository_of[$1]}]:-0}" second="${runners_up[${repository_of[$2]}]:-0}"
  [ "$first" -lt "$second" ] || { [ "$first" -eq "$second" ] && [ "${served_at[$(queue_of "$1")]:-0}" -lt "${served_at[$(queue_of "$2")]:-0}" ]; }
}

# Sets `next` to the runner to start, or to nothing when no job waits that a
# runner could take. A failed runner is not one: the hourly check frees it.
choose_next() {
  local unit
  next=""
  for unit in "${units[@]}"; do
    [ "${jobs_waiting[$(queue_of "$unit")]}" -gt 0 ] || continue
    [ "$(systemctl is-active "$unit" || true)" = inactive ] || continue
    if [ -z "$next" ] || goes_before "$unit" "$next"; then
      next="$unit"
    fi
  done
}

# What a job in this runner can still come to write, in GB. Only its workspace
# is known to be the job's, so the rest counts as not written yet.
still_to_write_gb() {
  local written
  written="$({ du --summarize --block-size=GB "${home_of[$1]}/.local/share/docker/volumes/work-${1%.service}" 2>/dev/null || true; } | cut --fields=1 | tr --complement --delete '0-9')"
  echo $((${job_gb_of[$1]} > ${written:-0} ? ${job_gb_of[$1]} - ${written:-0} : 0))
}

# Whether the disk holds the job of this runner on top of the ones that are
# running. When it does not, the job waits for one of those to end. With none
# running something else fills the disk, which nothing here can solve: a cache is
# never removed to make room.
has_room_for() {
  local unit free needed="${job_gb_of[$1]}"
  for unit in "${units[@]}"; do
    ! is_up "$unit" || needed=$((needed + $(still_to_write_gb "$unit")))
  done
  free="$(df --output=avail --block-size=GB /var/lib | tail --lines=1 | tr --complement --delete '0-9')"
  [ "$free" -lt "$needed" ] || return 0
  [ "$up" -gt 0 ] || fail "only $free GB is free on the server's disk and a job of ${1%.service} can write $needed, so none starts. See what fills the disk with: du -xsh /nix /var/log /var/lib/runner-*"
  echo "${1%.service} waits for a running job to end: $free GB is free on the disk and the jobs can write $needed."
  return 1
}

# Starts runners for waiting jobs until MAX_JOBS are up. The repository with the
# fewest runners up goes first, so a long queue in one never keeps another one
# waiting for more than a single job.
start_runners_for_waiting_jobs() {
  local up next repo queue
  count_runners
  [ "$up" -lt "$MAX_JOBS" ] || return 0
  count_waiting_jobs
  while [ "$up" -lt "$MAX_JOBS" ]; do
    choose_next
    [ -n "$next" ] || return 0
    has_room_for "$next" || return 0
    systemctl start "$next"
    repo="${repository_of[$next]}"
    queue="$(queue_of "$next")"
    up=$((up + 1))
    runners_up[$repo]=$((${runners_up[$repo]:-0} + 1))
    jobs_waiting[$queue]=$((${jobs_waiting[$queue]} - 1))
    served_at[$queue]="$(date +%s%N)"
  done
}

# Takes down the runners that are up for three minutes and got no job: theirs
# was cancelled, or a runner on another machine took it. They would keep a place
# that a waiting job of another repository needs.
release_runners_without_a_job() {
  local unit
  for unit in "${units[@]}"; do
    [ -n "$(find "$RUNTIME_DIRECTORY/${unit%.service}" -mmin +2 2>/dev/null)" ] || continue
    if is_up "$unit" && ! has_job "$unit"; then
      take_down "$unit" || true
    fi
  done
}

# Tells systemd every round that it is not stuck (WatchdogSec).
dispatch() {
  while true; do
    release_runners_without_a_job
    start_runners_for_waiting_jobs
    systemd-notify WATCHDOG=1
    sleep "$LOOK_EVERY_SECONDS"
  done
}

# A runner that failed stays down, so its failure is reported once and not
# every few seconds. This lets the dispatcher use it again every hour.
# TODO: so a failed runner is away for up to an hour. Starting it again at
# once, with a growing pause, would bring it back sooner at the price of a
# span per attempt.
hourly_check() {
  local unit up=0 restarted=0
  exec 9>"$RUNTIME_DIRECTORY/lock"
  if ! flock --nonblock 9; then
    send_span runner-server-check succeeded "The nightly maintenance is running."
    return
  fi
  for unit in "${units[@]}"; do
    if systemctl is-failed --quiet "$unit"; then
      systemctl reset-failed "$unit"
      restarted=$((restarted + 1))
    elif is_up "$unit"; then
      up=$((up + 1))
    fi
  done
  if systemctl is-failed --quiet "$DISPATCHER"; then
    systemctl reset-failed "$DISPATCHER"
    systemctl start --no-block "$DISPATCHER"
    restarted=$((restarted + 1))
  fi
  send_span runner-server-check succeeded "$up of at most $MAX_JOBS runners up, $restarted units may try again after a failure."
}

# Stops one runner once GitHub confirms that it is idle: deleting a runner's
# registration is refused while a job is assigned to it. Returns 1 while the
# runner is busy or between two registrations.
# TODO: GitHub does not document that refusal as a guarantee. The look for a
# running job afterwards catches a job that had started, not one assigned in
# the same second; a runner that can be told to finish its job and stop would
# need neither.
take_down() {
  local name="${1%.service}" id repo user
  read -r id repo user <"$RUNTIME_DIRECTORY/$name" 2>/dev/null || return 1
  if ! reply="$(timeout 30 gh api -X DELETE "repos/$repo/actions/runners/$id" 2>&1)"; then
    if [ "${refusals[$name]:-}" != "$reply" ]; then
      echo "$name stays up, GitHub did not remove its registration: $reply"
      refusals[$name]="$reply"
    fi
    return 1
  fi
  if has_job "$1"; then
    echo "$name stays up: GitHub removed its registration, but a job is running in it."
    return 1
  fi
  systemctl stop "$1"
}

# Takes every runner down without stopping a job, waiting at most the given
# number of minutes for the busy ones.
drain() {
  local deadline=$((SECONDS + $1 * 60)) unit busy
  while true; do
    busy=0
    for unit in "${units[@]}"; do
      case "$(systemctl is-active "$unit" || true)" in
        active) take_down "$unit" || busy=$((busy + 1)) ;;
        activating) systemctl stop "$unit" ;;
        deactivating) busy=$((busy + 1)) ;;
      esac
    done
    [ "$busy" -gt 0 ] || return 0
    [ "$SECONDS" -lt "$deadline" ] || return 1
    sleep 20
  done
}

# Removes every container, image and volume from every repository's daemon.
wipe() {
  local user
  for user in $(printf '%s\n' "${user_of[@]}" | sort --unique); do
    use_daemon_of "$user"
    empty_daemon
  done
}

nightly_maintenance() {
  exec 9>"$RUNTIME_DIRECTORY/lock"
  flock 9
  systemctl stop "$DISPATCHER"
  if ! drain "$DRAIN_PATIENCE_MINUTES"; then
    systemctl start --no-block "$DISPATCHER"
    fail "a job was still running after $DRAIN_PATIENCE_MINUTES minutes, so tonight's cleanup and reboot are skipped and waiting jobs get a runner again."
  fi
  wipe
  echo "Runners stopped and every container, image and volume removed. The machine reboots when this run ends."
}

read_runners
case "${1:-}" in
  dispatch) dispatch ;;
  slot) run_one_job ;;
  tidy) tidy ;;
  check) hourly_check ;;
  maintain) nightly_maintenance ;;
  report) report_failure "${2:?report needs the name of the unit that failed}" ;;
  *) fail "usage: runner-server.sh {dispatch|slot|tidy|check|maintain|report <unit>}" ;;
esac
