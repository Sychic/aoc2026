import aoc_bench

import day1

# Add an entry per day. Use `n: dayN.p1` while part 2 is unsolved, and
# `n: aoc_bench.parsed(dayN.parse, dayN.p1, dayN.p2)` for an untimed parse step.
aoc_bench.main({
    1: (day1.p1, day1.p2),
})
