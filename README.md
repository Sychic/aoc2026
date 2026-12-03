# AoC benchmark

Benchmarks Advent of Code solutions on GitHub Actions. On each push to `main`,
changed solutions are timed on a self-hosted runner and results are published to
the run summary and the [`results`](../../tree/results) branch.

Only solving is timed. The input is read before timing starts. Each part runs
repeatedly and the median time is reported. Parsing is timed as part of each
part, unless the day registers a separate parse step (see below).

Results are cached. A result is re-timed only when the user's directory, the
language shim, the input or the timing settings change. To re-time all results,
run the workflow manually with **force** or increment `BENCH_EPOCH` in the workflow.

## Adding a solution

1. Copy your language's template to `users/<name>/`. Names may contain only
   `[A-Za-z0-9_-]`.
   ```bash
   cp -r templates/<language>/. users/<name>/
   ```
2. Implement your solutions and register each day in the entrypoint (see below).
3. Push to `main`.

Each user uses one language. Supported: **Rust**, **Python**, **Haskell**.

### Parse step

A day can register a parse function. Its result is passed to both parts instead
of the input. Parse time is shown in the per-part breakdown but is not included
in a day's time or the rankings. Parsing must only transform the input; do not
solve the puzzle in it.

In Rust and Python, the parser runs again before every timed run, outside the
timer, so parts may modify the parsed data. In Haskell, the parsed data is fully
evaluated once and shared by all runs.

### Rust

Parts have the type `Fn(&[u8]) -> impl Display`. Register them in `src/main.rs`:
```rust
aoc_bench::main! {
    1 => (day1::p1, day1::p2),
    2 => (day2::p1),          // part 1 only
    3 => parse day3::parse => (day3::p1, day3::p2),
}
```
With `parse`, the parser has the type `Fn(&[u8]) -> T` and may borrow from the
input (e.g. `Vec<&str>`). Parts take `&T` or `&mut T`, where `T` is exactly the
parser's return type (`&Vec<i32>`, not `&[i32]`). Closures need an explicit
argument type.

### Python

Parts take a `str` and return a printable value. Register them in `main.py`:
```python
aoc_bench.main({
    1: (day1.p1, day1.p2),
    2: day2.p1,               # part 1 only
    3: aoc_bench.parsed(day3.parse, day3.p1, day3.p2),
})
```
With `parsed`, the parser takes the `str` and parts take its return value. Use
`parsed(parse, p1)` while part 2 is unsolved.
Solutions run on the runner's `python3` and may use the standard library only.
The template sets `PYTHONHASHSEED=0` for consistent set and dict ordering.

### Haskell

Parts take a strict `ByteString`, `Text` or `String` and return a value with
`Show` and `NFData` instances. Input conversion is not timed. Answers are fully
evaluated inside the timed region. Register parts in `src/Main.hs`:
```haskell
main = aocMain
  [ (1, parts Day1.p1 Day1.p2)
  , (2, partOne Day2.p1)      -- part 1 only
  , (3, parsed Day3.parse Day3.p1 Day3.p2)
  ]
```
With `parsed` (or `parsedOne` for part 1 only), the parser takes one of the
input types above and parts take its result, which needs an `NFData` instance.
List each day module under `other-modules` in `aoc.cabal`. Builds use GHC 9.12
with `-O2`. Hackage dependencies are supported.

## Inputs

All users are benchmarked on the same input for each day. Inputs are stored as
repository secrets and are written to `inputs/<day>.txt` only during workflow runs.

- **Adding a day:** create a secret named `INPUT_<day>` containing the input, then
  run the workflow manually (Actions → bench → Run workflow).
  ```bash
  gh secret set INPUT_3 < 3.txt
  ```
  Secrets are limited to 48 KB. For larger inputs, use `INPUT_<day>_GZ` with
  gzip-compressed, base64-encoded content:
  ```bash
  gzip -c 3.txt | base64 -w0 | gh secret set INPUT_3_GZ
  ```
- **Local runs:** place your input at `inputs/<day>.txt`, without zero padding
  (e.g. `inputs/2.txt`). The directory is gitignored.

In CI, stderr from failed runs is suppressed to prevent inputs from appearing in
public logs. Reproduce failures locally.

## Submission contract

| File | Description |
|---|---|
| `run.sh` | Required. Invoked as `bash run.sh <day> <input-path>` from `users/<name>/`. Should `exec` the solution. |
| `build.sh` | Optional. Builds the solution. Not timed. |

Solutions are built on a GitHub-hosted runner and benchmarked on a different
machine. The user directory is transferred without `target/`, `dist-newstyle/`
and `.stack-work/`. As a result:

- `build.sh` must copy compiled executables out of those directories, for example
  to `bin/`. The templates do this.
- Do not use `-march=native` or `target-cpu=native`. The benchmark CPU may not
  support the same instructions. Use `x86-64-v3` or lower.

The shim implements the following behaviour:

1. Reads the input from the path in the second argument before timing starts,
   and strips one trailing newline.
2. Exits with code `64` and no output if the day is not registered.
3. Prints results as `key: value` lines:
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
   parse_ns: <median ns>
   parse_min_ns: <min ns>
   parse_runs: <n>
   ```
   If only part 1 is registered, only the `p1*` keys are printed. The `parse*`
   keys are printed only for days with a parse step. Answers are not stored.
   Write debug output to stderr.

### Timing settings

| Variable | Default | Description |
|---|---|---|
| `AOC_BENCH_WARMUP_MS` | 50 | Untimed warmup per part. The first call always runs and provides the printed answer. |
| `AOC_BENCH_BUDGET_MS` | 200 | Time budget for timed runs per part. At least one run is performed. |
| `AOC_BENCH_MAX_RUNS` | 1000 | Maximum number of timed runs per part. |

Set warmup and budget to `0` to perform a single timed run.

Each run is limited to 60 s and each build to 15 min.

## Running locally

From the repository root:

```bash
bash bench/run-all.sh                 # all users, all days
bash bench/run-all.sh <user>          # one user
bash bench/run-all.sh <user> 2        # one user, one day
```

Results are written to `results/` (`summary.md`, `run.jsonl` and logs). You can
also run a solution directly, for example
`cargo run --release -- 2 ../../inputs/2.txt`.
