# AoC benchmark

Times everyone's Advent of Code solutions on GitHub Actions. Each push to `main`
times whatever changed on a dedicated self-hosted runner, reuses every result
that didn't change, and publishes a table to the run summary and the
[`results`](../../tree/results) branch.

A result is re-timed when the user's directory, their language's shim, the day's
input or the timing settings change. To re-time everything, run the workflow
manually with **force**, or bump `BENCH_EPOCH` in the workflow.

Only the solving is timed: the input is read before the timer starts, then each
part (parse + solve) is run repeatedly and the median is reported.

## Joining

1. Copy the template for your language into `users/<your-name>/`
   (`[A-Za-z0-9_-]` only):
   ```bash
   cp -r templates/<language>/. users/<your-name>/
   ```
2. Write your solutions and register each day in the root entrypoint (see below).
3. Push to `main`.

One language per user. Available shims: **Rust**, **Python**, **Haskell**. Coming soon: C, C++, Go, JS.

### Rust

Parts are `Fn(&[u8]) -> impl Display`. Register them in `src/main.rs`:
```rust
aoc_bench::main! {
    1 => (day1::p1, day1::p2),
    2 => (day2::p1),          // part 2 not solved yet
}
```

### Python

Parts take a `str` and return anything printable. Register them in `main.py`:
```python
aoc_bench.main({
    1: (day1.p1, day1.p2),
    2: day2.p1,               # part 2 not solved yet
})
```
This runs on the runner's `python3` with the standard library only. The template
fixes `PYTHONHASHSEED` so set/dict ordering, and therefore timing, is the same every run.

### Haskell

Parts take a strict `ByteString`, `Text` or `String` (converted before timing)
and return any answer with `Show` and `NFData`. Answers are fully evaluated
inside the timer. Register them in `src/Main.hs`:
```haskell
main = aocMain
  [ (1, parts Day1.p1 Day1.p2)
  , (2, partOne Day2.p1)      -- part 2 not solved yet
  ]
```
Add each day's module to `other-modules` in `aoc.cabal`. Builds use cabal with
GHC 9.12 and `-O2` (set in `cabal.project`). Hackage dependencies are fine:
they're compiled into the binary.

## Inputs

Everyone is benchmarked on the same input per day. Inputs aren't published:
they're stored as repository secrets and written to `inputs/<day>.txt` only
while the workflow runs.

- **Adding a day (maintainers):** create a secret named `INPUT_<day>` with the
  input as its value (`gh secret set INPUT_3 < 3.txt`), then run the workflow
  manually (Actions → bench → Run workflow).
  - Inputs over the 48 KB secret limit go in `INPUT_<day>_GZ` as gzip + base64:
    `gzip -c 3.txt | base64 -w0 | gh secret set INPUT_3_GZ`.
- **Locally:** put your own input at `inputs/<day>.txt` (no zero padding:
  `inputs/2.txt`). The folder is gitignored.

In CI, stderr from failed runs is hidden so a crash can't print the input into
the public logs. Reproduce failures locally.

## The contract

Your directory needs:

| File | Purpose |
|---|---|
| `run.sh` | **Required.** Called as `bash run.sh <day> <input-path>` with `users/<you>/` as the working directory. Should `exec` your program. |
| `build.sh` | Optional, untimed. Builds everything `run.sh` needs. |

**Builds happen on a different machine from the benchmark.** Your directory is
packed up without `target/`, `dist-newstyle/` or `.stack-work/` and shipped to the
benchmark runner, so:

- **Compiled languages:** `build.sh` must copy the final executable somewhere
  else, e.g. `bin/` (the templates already do this).
- **No `-march=native` or `target-cpu=native`:** the benchmark CPU may not support
  what the build CPU does, and the program would crash. `x86-64-v3` is the
  highest target that's reasonably safe.

Your program (the shim does all of this for you):

1. **Reads the input** from the path in argument 2. This happens outside the
   timer, and one trailing newline is stripped.
2. **Exits with code `64`** without printing anything if that day isn't
   registered.
3. **Prints `key: value` lines:**
   ```
   p1: <answer>
   p2: <answer>
   p1_ns: <median ns>
   p2_ns: <median ns>
   solve_ns: <p1_ns + p2_ns>
   p1_min_ns: <min ns>
   p2_min_ns: <min ns>
   p1_runs: <n>
   p2_runs: <n>
   ```
   Days with only part 1 solved print just the `p1*` keys. The runner ignores
   the answers and never stores them. Send debug output to stderr.

### Timing settings

| Env var | Default | Meaning |
|---|---|---|
| `AOC_BENCH_WARMUP_MS` | 50 | Untimed warmup per part. At least one call, which also provides the printed answer. |
| `AOC_BENCH_BUDGET_MS` | 200 | Time budget for timed runs per part. At least one run. |
| `AOC_BENCH_MAX_RUNS` | 1000 | Maximum number of timed runs per part. |

Set warmup and budget to `0` for a single quick timed call.

Limits: 60 s per run, 15 min per build.

## Running locally

From Git Bash or WSL at the repo root:

```bash
bash bench/run-all.sh                 # everyone, every day
bash bench/run-all.sh <user>          # one user
bash bench/run-all.sh <user> 2        # one user, one day
```

Results go to `results/` (`summary.md`, `run.jsonl`, logs). For a quick check
you can also run your program directly, e.g. `cargo run --release -- 2 ../../inputs/2.txt`.
