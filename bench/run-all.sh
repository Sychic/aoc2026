#!/usr/bin/env bash
# Builds and benchmarks every user on every day that has an input, one run at a
# time, then renders results/summary.md. Answers are never stored.
#
# With BENCH_PREVIOUS, results whose user sources, shim, input and settings are
# unchanged are copied over instead of re-timed, and users with nothing left to
# time aren't built. This assumes every run happens on the same hardware.
#
# Usage: bench/run-all.sh [user] [day]
#   BENCH_PREVIOUS      previous run.jsonl to reuse results from
#   BENCH_FORCE=1       ignore BENCH_PREVIOUS and re-time everything
#   BENCH_EPOCH         part of the cache key; bump to invalidate all results (default: 1)
#   BENCH_PLAN=file     plan only: append users that need building/timing to file, run nothing
#   BENCH_SKIP_BUILD=1  use existing builds (CI builds in a separate job)
#   BENCH_OUT           output directory (default: results/)
#   BENCH_RUN_TIMEOUT   hard limit per run (default: 60s)
#   BENCH_CPU           core to pin runs to with taskset (default: an idle core, see bench/quiet-cpu.py)
# Inputs are read from inputs/<day>.txt (gitignored; CI writes them from secrets).
# In CI, stderr of failed runs is hidden so it can't leak inputs into public logs.
#   AOC_BENCH_*         passed through to the shims (see README)
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"

only_user=${1:-}
only_day=${2:-}
out=${BENCH_OUT:-$root/results}
run_timeout=${BENCH_RUN_TIMEOUT:-60s}
plan_file=${BENCH_PLAN:-}
budget_ms=${AOC_BENCH_BUDGET_MS:-200}
warmup_ms=${AOC_BENCH_WARMUP_MS:-50}
max_runs=${AOC_BENCH_MAX_RUNS:-1000}
epoch=${BENCH_EPOCH:-1}
settings=$budget_ms/$warmup_ms/$max_runs/$epoch

mkdir -p "$out"
rm -rf "$out/logs" "$out/tmp"
rm -f "$out/run.jsonl" "$out/meta.json" "$out/summary.md"
mkdir -p "$out/logs" "$out/tmp"
: >"$out/run.jsonl"

python=
for p in python3 python; do
  if "$p" -c '' 2>/dev/null; then
    python=$p
    break
  fi
done

# Numeric keys read from the shim output. p1/p2 (the answers) are deliberately ignored.
# parse_* are only printed for days with a parse step and are informational.
num_keys=(p1_ns p2_ns solve_ns p1_min_ns p2_min_ns p1_runs p2_runs parse_ns parse_min_ns parse_runs bench_cpu bench_attempts bench_noise_pct)

json_str() {
  local s=${1//\\/\\\\}
  s=${s//\"/\\\"}
  printf '"%s"' "$s"
}

num_or_null() {
  if [[ $1 =~ ^[0-9]+$ ]]; then echo "$1"; else echo null; fi
}

# Git object hash of a path at HEAD, suffixed -dirty if tracked files changed.
# CI checks out HEAD exactly, and builds may touch tracked files (e.g. Cargo.lock),
# so the dirty check only applies to local runs.
git_hash() {
  local h
  h=$(git rev-parse -q --verify "HEAD:$1" 2>/dev/null) || { echo untracked; return; }
  if [[ -z ${GITHUB_ACTIONS:-} && -n $(git status --porcelain --untracked-files=no -- "$1" 2>/dev/null) ]]; then
    h+=-dirty
  fi
  echo "$h"
}

cacheable() { # hashes...
  local h
  for h in "$@"; do
    if [[ $h == untracked || $h == *-dirty ]]; then return 1; fi
  done
}

cache_index=$out/tmp/cache.tsv
: >"$cache_index"
if [[ -n ${BENCH_PREVIOUS:-} && -s ${BENCH_PREVIOUS:-} && -z ${BENCH_FORCE:-} ]]; then
  if [[ -z $python ]]; then
    echo "python is required to read BENCH_PREVIOUS" >&2
    exit 1
  fi
  "$python" bench/cache.py "$BENCH_PREVIOUS" >"$cache_index"
fi

cache_lookup() { # key; prints the cached row, if any
  awk -F'\t' -v k="$1" '$1 == k { print $2; exit }' "$cache_index"
}

cpu=$(sed -n '/^model name/{s/^[^:]*:[[:space:]]*//;s/[[:space:]]*$//;p;q;}' /proc/cpuinfo 2>/dev/null || true)
cpu=${cpu:-unknown}
nproc_count=$(nproc 2>/dev/null || echo null)
# --verify -q prints nothing on failure (plain rev-parse echoes "HEAD" when there are no commits).
sha=$(git rev-parse -q --verify HEAD 2>/dev/null || echo unknown)
ts=$(date -u +%Y-%m-%dT%H:%M:%SZ)
image=${ImageOS:-${RUNNER_NAME:-local}}${ImageVersion:+ $ImageVersion}

limit=()
if command -v timeout >/dev/null; then
  limit=(timeout --kill-after=5s "$run_timeout")
fi
pin=()
if [[ -n ${BENCH_CPU:-} ]] && command -v taskset >/dev/null; then
  pin=(taskset -c "$BENCH_CPU")
elif [[ -n $python && -r /proc/stat ]]; then
  pin=("$python" "$root/bench/quiet-cpu.py")
fi

# Days: inputs/<n>.txt, sorted numerically.
days=()
for f in inputs/*.txt; do
  [[ -f $f ]] || continue
  d=$(basename "$f" .txt)
  if [[ ! $d =~ ^[0-9]+$ ]]; then
    echo "skipping $f: name must be <day>.txt" >&2
    continue
  fi
  if [[ -z $only_day || $((10#$d)) == $((10#$only_day)) ]]; then
    days+=("$d")
  fi
done
if ((${#days[@]} > 0)); then
  mapfile -t days < <(printf '%s\n' "${days[@]}" | sort -n)
else
  echo "no inputs found in inputs/" >&2
fi
# Inputs aren't tracked (they come from secrets), so hash their contents.
declare -A input_hashes=()
for d in "${days[@]}"; do
  input_hashes[$d]=$(git hash-object "inputs/$d.txt" 2>/dev/null || echo untracked)
done

mapfile -t users < <(bash bench/list-users.sh)

emit() { # status [values for num_keys...]
  local status=$1
  shift
  local vals=("$@") row i
  row="{\"sha\":\"$sha\",\"ts\":\"$ts\",\"cpu\":$(json_str "$cpu"),\"user\":\"$user\",\"lang\":\"$lang\""
  row+=",\"day\":$((10#$day)),\"status\":\"$status\""
  for i in "${!num_keys[@]}"; do
    row+=",\"${num_keys[i]}\":${vals[i]:-null}"
  done
  row+=",\"src_hash\":\"$src_hash\",\"shim_hash\":\"$shim_hash\",\"input_hash\":\"$input_hash\""
  row+=",\"settings\":\"$settings\"}"
  printf '%s\n' "$row" >>"$out/run.jsonl"
}

report_failure() { # message
  # In CI, logs and artifacts are public and stderr could contain the private
  # input, so only the failure type is shown there.
  if [[ -n ${GITHUB_ACTIONS:-} ]]; then
    echo "::warning title=Benchmark failure::$user day $day: $1 (stderr hidden; reproduce locally)"
  else
    echo "  ! $user day $day: $1"
    if [[ -s $stderr ]]; then
      tail -n 20 "$stderr" | sed 's/^/    /'
      cp "$stderr" "$out/logs/$user-$day.stderr"
    fi
  fi
}

get_key() { # key file
  sed -n "s/^$1:[[:space:]]*\([0-9][0-9]*\)[[:space:]]*\$/\1/p" "$2" | tail -n 1
}

stdout=$out/tmp/stdout
stderr=$out/tmp/stderr
users_json=()
timed=0
reused=0

for user in "${users[@]}"; do
  if [[ -n $only_user && $user != "$only_user" ]]; then
    continue
  fi
  dir=users/$user
  lang=$(bash bench/detect-lang.sh "$dir")
  users_json+=("{\"name\":\"$user\",\"lang\":\"$lang\"}")
  src_hash=$(git_hash "$dir")
  shim_dir=shims/$lang
  if [[ $lang == cpp ]]; then shim_dir=shims/c; fi
  shim_hash=$(git_hash "$shim_dir")

  # Reuse what we can; whatever is left is stale and gets timed.
  stale_days=()
  for day in "${days[@]}"; do
    input_hash=${input_hashes[$day]}
    row=
    if cacheable "$src_hash" "$shim_hash" "$input_hash"; then
      row=$(cache_lookup "$user|$((10#$day))|$src_hash|$shim_hash|$input_hash|$settings")
    fi
    if [[ -n $row ]]; then
      printf '%s\n' "$row" >>"$out/run.jsonl"
      reused=$((reused + 1))
    else
      stale_days+=("$day")
    fi
  done
  if ((${#stale_days[@]} == 0)); then
    echo "$user: all days cached"
    continue
  fi
  echo "$user: ${#stale_days[@]} day(s) to time"
  if [[ -n $plan_file ]]; then
    echo "$user" >>"$plan_file"
    continue
  fi

  if [[ -z ${BENCH_SKIP_BUILD:-} ]]; then
    BENCH_OUT=$out bash bench/build-user.sh "$user" || true
  fi
  build_status=ok
  if [[ -f $dir/.bench-build-failed ]]; then
    build_status=build_failed
  elif [[ ! -f $dir/.bench-built ]]; then
    # Happens in CI if the build job died before packing; not cached.
    echo "  ! $user: no build found"
    build_status=build_failed
  fi

  for day in "${stale_days[@]}"; do
    input_hash=${input_hashes[$day]}
    timed=$((timed + 1))
    if [[ $build_status != ok ]]; then
      emit build_failed
      continue
    fi

    set +e
    (cd "$dir" && "${limit[@]}" "${pin[@]}" bash run.sh "$day" "$root/inputs/$day.txt") >"$stdout" 2>"$stderr"
    code=$?
    set -e

    case $code in
      0)
        vals=()
        for k in "${num_keys[@]}"; do
          vals+=("$(get_key "$k" "$stdout")")
        done
        if [[ -n ${vals[0]} ]]; then
          emit ok "${vals[@]}"
          echo "  $user day $day: ok (p1 ${vals[0]} ns${vals[1]:+, p2 ${vals[1]} ns})${vals[10]:+ on cpu ${vals[10]}, attempt ${vals[11]}, noise ${vals[12]}%}"
        else
          emit error
          report_failure "output has no p1_ns line"
        fi
        ;;
      64)
        emit unimplemented
        ;;
      124 | 137)
        emit timeout
        report_failure "timed out after $run_timeout"
        ;;
      *)
        emit error
        report_failure "exit code $code"
        ;;
    esac
    # stdout contains the answers; never keep it.
    rm -f "$stdout"
  done
done

echo "timed $timed, reused $reused"
if [[ -n $plan_file ]]; then
  rm -rf "$out/tmp"
  exit 0
fi

days_num=()
for d in "${days[@]}"; do days_num+=("$((10#$d))"); done
{
  printf '{"sha":"%s","ts":"%s","cpu":%s,"nproc":%s,"image":%s,' \
    "$sha" "$ts" "$(json_str "$cpu")" "$nproc_count" "$(json_str "$image")"
  printf '"budget_ms":%s,"warmup_ms":%s,"max_runs":%s,"epoch":%s,"timed":%s,"reused":%s,' \
    "$(num_or_null "$budget_ms")" "$(num_or_null "$warmup_ms")" "$(num_or_null "$max_runs")" \
    "$(json_str "$epoch")" "$timed" "$reused"
  printf '"days":[%s],"users":[%s]}\n' \
    "$(IFS=,; echo "${days_num[*]}")" "$(IFS=,; echo "${users_json[*]}")"
} >"$out/meta.json"
rm -rf "$out/tmp"

if [[ -n $python ]]; then
  "$python" bench/summarize.py "$out"
  echo
  cat "$out/summary.md"
else
  echo "python not found; skipping summary (raw results in $out/run.jsonl)" >&2
fi
