# AoC benchmark

| Day | Nyx-python (python) | Nyx-rust (rust) |
|---:|---:|---:|
| 1 | 510.8 µs | **13.4 µs** |
| 2 | 4.6 µs | **187 ns** |
| **Total** | 515.4 µs (2 days) | 13.6 µs (2 days) |

**Bold** = fastest complete solution for the day. Totals only include days with both parts solved.

<details><summary>Per-part breakdown (median / min)</summary>

| Day | User | Part 1 | Part 2 | Runs (p1 / p2) | Parse (not ranked) | Measured at |
|---:|---|---:|---:|---:|---:|---|
| 1 | Nyx-python | 255.8 µs / 249.1 µs | 255.1 µs / 248.8 µs | 770 / 770 | — | `e384031` |
| 1 | Nyx-rust | 5.5 µs / 5.2 µs | 7.9 µs / 6.6 µs | 1000 / 1000 | — | `e384031` |
| 2 | Nyx-python | 4.1 µs / 4.0 µs | 428 ns / 416 ns | 1000 / 1000 | — | `e384031` |
| 2 | Nyx-rust | 156 ns / 153 ns | 31 ns / 29 ns | 1000 / 1000 | — | `e384031` |

</details>

<sub>Median of up to 1000 runs per part (200 ms budget, 50 ms warmup) · Intel(R) Xeon(R) Platinum 8481C CPU @ 2.70GHz · 104 vCPUs · image aoc-bench · commit `e384031` · 2026-12-03T05:41:19Z · 4 timed, 0 reused from earlier runs</sub>
