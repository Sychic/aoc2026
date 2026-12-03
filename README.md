# AoC benchmark

| Day | Nyx-python (python) | Nyx-rust (rust) |
|---:|---:|---:|
| 1 | 519.7 µs | **10.6 µs** |
| 2 | 4.6 µs | **241 ns** |
| **Total** | 524.3 µs (2 days) | 10.9 µs (2 days) |

**Bold** = fastest complete solution for the day. Totals only include days with both parts solved.

<details><summary>Per-part breakdown (median / min)</summary>

| Day | User | Part 1 | Part 2 | Runs (p1 / p2) | Measured at |
|---:|---|---:|---:|---:|---|
| 1 | Nyx-python | 261.9 µs / 250.2 µs | 257.9 µs / 248.6 µs | 614 / 751 | `fd9a04c` |
| 1 | Nyx-rust | 5.2 µs / 5.1 µs | 5.5 µs / 5.4 µs | 1000 / 1000 | `fd9a04c` |
| 2 | Nyx-python | 4.1 µs / 4.0 µs | 435 ns / 412 ns | 1000 / 1000 | `fd9a04c` |
| 2 | Nyx-rust | 200 ns / 158 ns | 41 ns / 30 ns | 1000 / 1000 | `fd9a04c` |

</details>

<sub>Median of up to 1000 runs per part (200 ms budget, 50 ms warmup) · Intel(R) Xeon(R) Platinum 8481C CPU @ 2.70GHz · 4 vCPUs · image aoc-bench · commit `fd9a04c` · 2026-12-03T04:54:41Z · 4 timed, 0 reused from earlier runs</sub>
