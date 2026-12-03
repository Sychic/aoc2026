# AoC benchmark

| Day | Nyx-python (python) | Nyx-rust (rust) |
|---:|---:|---:|
| 1 | 182.4 µs | **2.2 µs** |
| 2 | 3.8 µs | **167 ns** |
| **Total** | 186.2 µs (2 days) | 2.4 µs (2 days) |

**Bold** = fastest complete solution for the day. Totals only include days with both parts solved.

<details><summary>Per-part breakdown (median / min)</summary>

| Day | User | Part 1 | Part 2 | Runs (p1 / p2) | Parse (not ranked) | Measured at |
|---:|---|---:|---:|---:|---:|---|
| 1 | Nyx-python | 92.6 µs / 76.6 µs | 89.8 µs / 76.9 µs | 854 / 867 | 132.4 µs / 110.9 µs | `0efb4cf` |
| 1 | Nyx-rust | 940 ns / 916 ns | 1.3 µs / 1.2 µs | 1000 / 1000 | 4.0 µs / 3.9 µs | `0efb4cf` |
| 2 | Nyx-python | 3.5 µs / 3.3 µs | 325 ns / 309 ns | 1000 / 1000 | 97 ns / 91 ns | `0efb4cf` |
| 2 | Nyx-rust | 141 ns / 138 ns | 26 ns / 25 ns | 1000 / 1000 | — | `0efb4cf` |

</details>

<sub>Median of up to 1000 runs per part (200 ms budget, 50 ms warmup) · Intel(R) Xeon(R) Platinum 8481C CPU @ 2.70GHz · 104 vCPUs · image aoc-bench · commit `0efb4cf` · 2026-12-03T07:14:31Z · 4 timed, 0 reused from earlier runs</sub>
