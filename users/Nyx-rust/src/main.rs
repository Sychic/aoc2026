mod day1;
mod day2;

aoc_bench::main! {
    1 => parse day1::parse => (day1::p1, day1::p2),
    2 => (day2::p1, day2::p2),
}
