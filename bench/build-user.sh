#!/usr/bin/env bash
# Builds one user's solutions (untimed). Leaves a .bench-built or
# .bench-build-failed marker in the user's directory for run-all.sh.
# Usage: bench/build-user.sh <user>
#   BENCH_BUILD_TIMEOUT  hard limit for build.sh (default: 15m)
#   BENCH_OUT            where logs go (default: results/)
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
user=$1
dir=$root/users/$user
log_dir=${BENCH_OUT:-$root/results}/logs
log=$log_dir/$user-build.log

mkdir -p "$log_dir"
rm -f "$dir/.bench-built" "$dir/.bench-build-failed"
if [[ ! -f $dir/build.sh ]]; then
  echo "$user: no build.sh, nothing to build"
  touch "$dir/.bench-built"
  exit 0
fi

limit=()
if command -v timeout >/dev/null; then
  limit=(timeout --kill-after=10s "${BENCH_BUILD_TIMEOUT:-15m}")
fi

echo "$user: building"
if (cd "$dir" && "${limit[@]}" bash build.sh) >"$log" 2>&1; then
  touch "$dir/.bench-built"
  echo "$user: build ok"
else
  code=$?
  touch "$dir/.bench-build-failed"
  echo "$user: build failed (exit $code), last lines of $log:" >&2
  tail -n 50 "$log" | sed 's/^/    /' >&2
  exit "$code"
fi
