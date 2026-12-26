#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
work="$(mktemp -d /tmp/tdrive-release-retry.XXXXXX)"
trap 'rm -rf "$work"' EXIT

mkdir -p "$work/bin"
cat > "$work/bin/gh" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$GH_STUB_LOG"
case "${1:-} ${2:-}" in
  "workflow run")
    exit 0
    ;;
  "run list")
    id="$(head -n 1 "$GH_STUB_DIR/runs.txt")"
    if [ "$(wc -l < "$GH_STUB_DIR/runs.txt")" -gt 1 ]; then
      tail -n +2 "$GH_STUB_DIR/runs.txt" > "$GH_STUB_DIR/runs.txt.tmp"
      mv "$GH_STUB_DIR/runs.txt.tmp" "$GH_STUB_DIR/runs.txt"
    fi
    printf '%s\n' "$id"
    ;;
  "run view")
    cat "$GH_STUB_DIR/status.txt"
    ;;
  *)
    exit 1
    ;;
esac
SH
chmod 755 "$work/bin/gh"

run_retry() {
  GH_STUB_DIR="$work" GH_STUB_LOG="$work/gh.log" \
  TDRIVE_RELEASE_DISPATCHED="$work/dispatched.txt" \
  TDRIVE_RELEASE_POLL_SECONDS=0 TDRIVE_RELEASE_ATTEMPTS=1 \
    PATH="$work/bin:$PATH" bash "$SCRIPT_DIR/release-retry.sh" > "$work/out" 2>&1
}

reset_case() {
  : > "$work/gh.log"
  rm -f "$work/dispatched.txt"
  printf '%s\n' "$1" > "$work/runs.txt"
  printf 'completed success\n' > "$work/status.txt"
}

# A stale list response repeats the previous run id; it must be skipped until
# the freshly dispatched run id appears, and only that run may be recorded.
reset_case "$(printf '111\n111\n111\n222')"
run_retry
[ "$(grep -c '^workflow run' "$work/gh.log")" -eq 1 ]
[ "$(cat "$work/dispatched.txt")" = "222" ]

# A run id this loop already dispatched is skipped even when the list reports
# it after a new dispatch; the next unseen id is the one to wait on.
reset_case "$(printf '100\n333\n333\n444')"
printf '333\n' > "$work/dispatched.txt"
run_retry
[ "$(grep -c '^workflow run' "$work/gh.log")" -eq 1 ]
[ "$(sort "$work/dispatched.txt" | tr '\n' ' ')" = "333 444 " ]

# Repeating an already-dispatched id is not a new run: fail rather than
# dispatching a second time.
reset_case "$(printf '100\n555\n555\n555\n555')"
printf '555\n' > "$work/dispatched.txt"
if run_retry; then
  echo 'release retry accepted an already-dispatched run id' >&2
  exit 1
fi
[ "$(grep -c '^workflow run' "$work/gh.log")" -eq 1 ]

echo 'Release retry dispatch guard skips repeated run ids'
