"""Benchmark shim for AoC solutions written in Python.

Register your days with main() in your root entrypoint:

    import aoc_bench
    import day1, day2

    aoc_bench.main({
        1: (day1.p1, day1.p2),
        2: day2.p1,             # part 2 not solved yet
    })

Each part takes the input as a str (one trailing newline stripped) and returns
anything printable. The shim reads the input untimed, times each part
repeatedly, and prints the output protocol described in the repository README.
"""
import os
import sys
import time

EXIT_UNIMPLEMENTED = 64


def main(days):
    """Runs the day given on the command line: `main.py <day> [input-path]`."""
    day = _day_arg()
    parts = days.get(day)
    if parts is None:
        sys.exit(EXIT_UNIMPLEMENTED)
    if callable(parts):
        parts = (parts,)
    if not 1 <= len(parts) <= 2:
        raise ValueError(f"day {day}: expected (p1,) or (p1, p2), got {len(parts)} parts")

    text = _read_input(day)
    cfg = _Config.from_env()
    results = [_measure(part, text, cfg) for part in parts]

    lines = [f"p{i}: {answer}" for i, (answer, _) in enumerate(results, 1)]
    lines += [f"p{i}_ns: {s.median_ns}" for i, (_, s) in enumerate(results, 1)]
    if len(results) == 2:
        lines.append(f"solve_ns: {results[0][1].median_ns + results[1][1].median_ns}")
    lines += [f"p{i}_min_ns: {s.min_ns}" for i, (_, s) in enumerate(results, 1)]
    lines += [f"p{i}_runs: {s.runs}" for i, (_, s) in enumerate(results, 1)]
    print("\n".join(lines), flush=True)


def _day_arg():
    try:
        return int(sys.argv[1])
    except (IndexError, ValueError):
        print("usage: main.py <day> [input-path]", file=sys.stderr)
        sys.exit(2)


def _read_input(day):
    """Reads argv[2] (default ../../inputs/<day>.txt), stripping one trailing newline."""
    path = sys.argv[2] if len(sys.argv) > 2 else f"../../inputs/{day}.txt"
    try:
        with open(path, "rb") as f:
            data = f.read()
    except OSError as e:
        print(f"failed to read {path}: {e}", file=sys.stderr)
        sys.exit(1)
    if data.endswith(b"\n"):
        data = data[:-1]
    return data.decode("utf-8")


class _Config:
    def __init__(self, warmup_ns, budget_ns, max_runs):
        self.warmup_ns = warmup_ns
        self.budget_ns = budget_ns
        self.max_runs = max_runs

    @classmethod
    def from_env(cls):
        def var(name, default):
            try:
                return int(os.environ[name])
            except (KeyError, ValueError):
                return default

        return cls(
            warmup_ns=var("AOC_BENCH_WARMUP_MS", 50) * 1_000_000,
            budget_ns=var("AOC_BENCH_BUDGET_MS", 200) * 1_000_000,
            max_runs=max(1, var("AOC_BENCH_MAX_RUNS", 1000)),
        )


class _Stats:
    def __init__(self, samples):
        samples.sort()
        n = len(samples)
        mid = n // 2
        self.median_ns = samples[mid] if n % 2 else (samples[mid - 1] + samples[mid]) // 2
        self.min_ns = samples[0]
        self.runs = n


def _measure(part, text, cfg):
    clock = time.perf_counter_ns

    # The first call doubles as warmup and provides the answer we print.
    warmup_start = clock()
    answer = part(text)
    while clock() - warmup_start < cfg.warmup_ns:
        part(text)

    samples = []
    bench_start = clock()
    while True:
        start = clock()
        result = part(text)
        elapsed = clock() - start
        # Free the result outside the timed region (rebinding would free it inside the next one).
        del result
        samples.append(elapsed)
        if len(samples) >= cfg.max_runs or clock() - bench_start >= cfg.budget_ns:
            break
    return answer, _Stats(samples)
