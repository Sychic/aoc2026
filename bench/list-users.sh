#!/usr/bin/env bash
# Lists benchmarkable users: directories under users/ that contain a run.sh.
# Usage: bench/list-users.sh [--json]
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)

names=()
for dir in "$root"/users/*/; do
  [[ -d $dir ]] || continue
  name=$(basename "$dir")
  if [[ ! $name =~ ^[A-Za-z0-9_-]+$ ]]; then
    echo "skipping users/$name: name must match [A-Za-z0-9_-]+" >&2
    continue
  fi
  if [[ ! -f $dir/run.sh ]]; then
    echo "skipping users/$name: no run.sh" >&2
    continue
  fi
  names+=("$name")
done

if [[ ${1:-} == --json ]]; then
  if ((${#names[@]} == 0)); then
    echo '[]'
  else
    json=$(printf '"%s",' "${names[@]}")
    echo "[${json%,}]"
  fi
elif ((${#names[@]} > 0)); then
  printf '%s\n' "${names[@]}"
fi
