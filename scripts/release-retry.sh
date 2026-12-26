#!/usr/bin/env bash
# Dispatch the release workflow and wait for each run to finish, retrying when
# a run does not succeed.
#
# Every dispatched run id is recorded in a state file. A run id that has already
# been dispatched is never treated as the result of a fresh dispatch: the loop
# keeps waiting for a genuinely new run instead of dispatching again, so a
# stale or slow `gh run list` response cannot duplicate the release run.
set -euo pipefail

repo="${TDRIVE_RELEASE_REPO:-Coobyk/bloodytdrive}"
workflow="${TDRIVE_RELEASE_WORKFLOW:-release.yml}"
ref="${TDRIVE_RELEASE_REF:-v3.0.0}"
attempts="${TDRIVE_RELEASE_ATTEMPTS:-6}"
poll_seconds="${TDRIVE_RELEASE_POLL_SECONDS:-15}"
state_file="${TDRIVE_RELEASE_DISPATCHED:-${XDG_STATE_HOME:-${HOME:-/tmp}/.local/state}/tdrive/release-dispatched.txt}"

log() { printf 'release-retry: %s\n' "$*"; }
die() { printf 'release-retry: %s\n' "$*" >&2; exit 1; }

newest_run_id() {
  gh run list -R "$repo" -L 1 --json databaseId --jq '.[0].databaseId' 2>/dev/null || true
}

was_dispatched() {
  [ -f "$state_file" ] && grep -qxF "$1" "$state_file"
}

record_dispatch() {
  mkdir -p "$(dirname "$state_file")"
  printf '%s\n' "$1" >> "$state_file"
}

wait_for_new_run() {
  local before="$1" candidate
  local tries=$(( 60 / (poll_seconds > 0 ? poll_seconds : 1) ))
  [ "$tries" -ge 1 ] || tries=1
  for _ in $(seq 1 "$tries"); do
    candidate="$(newest_run_id)"
    if [ -n "$candidate" ] && [ "$candidate" != "$before" ] && ! was_dispatched "$candidate"; then
      printf '%s\n' "$candidate"
      return 0
    fi
    sleep "$poll_seconds"
  done
  return 1
}

wait_for_completion() {
  local run_id="$1" line
  while true; do
    line="$(gh run view "$run_id" -R "$repo" --json status,conclusion --jq '.status + " " + (.conclusion // "")' 2>/dev/null || true)"
    case "$line" in
      "completed "*) printf '%s\n' "$line"; return 0 ;;
    esac
    sleep "$poll_seconds"
  done
}

for ((attempt = 1; attempt <= attempts; attempt++)); do
  before="$(newest_run_id)"
  gh workflow run "$workflow" -R "$repo" --ref "$ref" >/dev/null
  if ! run_id="$(wait_for_new_run "$before")"; then
    die "no new run appeared after dispatch attempt $attempt"
  fi
  record_dispatch "$run_id"
  log "attempt $attempt dispatched run $run_id"
  result="$(wait_for_completion "$run_id")"
  log "attempt $attempt finished: $result"
  case "$result" in
    *success) exit 0 ;;
  esac
done

die "release workflow did not succeed after $attempts attempts"
