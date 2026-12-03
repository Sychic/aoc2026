import aoc_bench

import day1
import day2

aoc_bench.main({
    1: aoc_bench.parsed(day1.parse, day1.p1, day1.p2),
    2: aoc_bench.parsed(day2.parse, day2.p1, day2.p2),
})
