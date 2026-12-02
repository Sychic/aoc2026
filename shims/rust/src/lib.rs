//! Benchmark shim for AoC solutions written in Rust.
//!
//! Register your days with [`main!`] and the shim takes care of reading the
//! input (untimed), timing each part, and printing the output protocol the
//! runner expects. See the repository README for the full contract.

use std::fmt::Display;
use std::hint::black_box;
use std::time::{Duration, Instant};

/// Exit code telling the runner that the requested day isn't implemented.
pub const EXIT_UNIMPLEMENTED: i32 = 64;

/// Generates `fn main` dispatching on the day passed as the first argument.
///
/// ```ignore
/// aoc_bench::main! {
///     1 => (day1::p1, day1::p2),
///     2 => (day2::p1),            // part 2 not solved yet
/// }
/// ```
///
/// Each part is any `Fn(&[u8]) -> impl Display`.
#[macro_export]
macro_rules! main {
    ($($day:literal => ($p1:expr $(, $p2:expr)?)),* $(,)?) => {
        fn main() {
            let day = $crate::day_arg();
            match day {
                $($day => $crate::__run!(day, $p1 $(, $p2)?),)*
                _ => ::std::process::exit($crate::EXIT_UNIMPLEMENTED),
            }
        }
    };
}

#[doc(hidden)]
#[macro_export]
macro_rules! __run {
    ($day:expr, $p1:expr) => {
        $crate::run_p1($day, $p1)
    };
    ($day:expr, $p1:expr, $p2:expr) => {
        $crate::run($day, $p1, $p2)
    };
}

/// Benchmarks both parts of `day` and prints the results.
pub fn run<A: Display, B: Display>(
    day: u32,
    p1: impl Fn(&[u8]) -> A,
    p2: impl Fn(&[u8]) -> B,
) {
    let input = read_input(day);
    let cfg = Config::from_env();
    let (a, s1) = measure(p1, &input, &cfg);
    let (b, s2) = measure(p2, &input, &cfg);
    println!("p1: {a}");
    println!("p2: {b}");
    println!("p1_ns: {}", s1.median_ns);
    println!("p2_ns: {}", s2.median_ns);
    println!("solve_ns: {}", s1.median_ns + s2.median_ns);
    println!("p1_min_ns: {}", s1.min_ns);
    println!("p2_min_ns: {}", s2.min_ns);
    println!("p1_runs: {}", s1.runs);
    println!("p2_runs: {}", s2.runs);
}

/// Benchmarks part 1 only, for days where part 2 isn't solved yet.
pub fn run_p1<A: Display>(day: u32, p1: impl Fn(&[u8]) -> A) {
    let input = read_input(day);
    let cfg = Config::from_env();
    let (a, s1) = measure(p1, &input, &cfg);
    println!("p1: {a}");
    println!("p1_ns: {}", s1.median_ns);
    println!("p1_min_ns: {}", s1.min_ns);
    println!("p1_runs: {}", s1.runs);
}

#[doc(hidden)]
pub fn day_arg() -> u32 {
    match std::env::args().nth(1).and_then(|s| s.parse().ok()) {
        Some(day) => day,
        None => {
            eprintln!("usage: <binary> <day> [input-path]");
            std::process::exit(2);
        }
    }
}

/// Reads the input from the second argument (default `../../inputs/<day>.txt`)
/// and strips one trailing newline.
fn read_input(day: u32) -> Vec<u8> {
    let path = std::env::args()
        .nth(2)
        .unwrap_or_else(|| format!("../../inputs/{day}.txt"));
    let mut input = std::fs::read(&path).unwrap_or_else(|e| {
        eprintln!("failed to read {path}: {e}");
        std::process::exit(1);
    });
    if input.last() == Some(&b'\n') {
        input.pop();
    }
    input
}

struct Config {
    warmup: Duration,
    budget: Duration,
    max_runs: usize,
}

impl Config {
    fn from_env() -> Self {
        fn var(name: &str, default: u64) -> u64 {
            std::env::var(name)
                .ok()
                .and_then(|v| v.parse().ok())
                .unwrap_or(default)
        }
        Config {
            warmup: Duration::from_millis(var("AOC_BENCH_WARMUP_MS", 50)),
            budget: Duration::from_millis(var("AOC_BENCH_BUDGET_MS", 200)),
            max_runs: var("AOC_BENCH_MAX_RUNS", 1000).max(1) as usize,
        }
    }
}

struct Stats {
    median_ns: u64,
    min_ns: u64,
    runs: usize,
}

impl Stats {
    fn from_samples(mut samples: Vec<u64>) -> Self {
        samples.sort_unstable();
        let n = samples.len();
        let median_ns = if n % 2 == 1 {
            samples[n / 2]
        } else {
            (samples[n / 2 - 1] + samples[n / 2]) / 2
        };
        Stats { median_ns, min_ns: samples[0], runs: n }
    }
}

fn measure<T>(f: impl Fn(&[u8]) -> T, input: &[u8], cfg: &Config) -> (T, Stats) {
    // The first call doubles as warmup and provides the answer we print.
    let warmup_start = Instant::now();
    let answer = f(black_box(input));
    while warmup_start.elapsed() < cfg.warmup {
        black_box(f(black_box(input)));
    }

    let mut samples = Vec::with_capacity(cfg.max_runs.min(100_000));
    let bench_start = Instant::now();
    loop {
        let start = Instant::now();
        // black_box forces the result to exist before the timer is read.
        let result = black_box(f(black_box(input)));
        let elapsed = start.elapsed();
        // Dropping the result happens outside the timed region.
        drop(result);
        samples.push(elapsed.as_nanos() as u64);
        if samples.len() >= cfg.max_runs || bench_start.elapsed() >= cfg.budget {
            break;
        }
    }
    (answer, Stats::from_samples(samples))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn median_odd_and_even() {
        assert_eq!(Stats::from_samples(vec![5, 1, 3]).median_ns, 3);
        assert_eq!(Stats::from_samples(vec![4, 1, 3, 2]).median_ns, 2);
        assert_eq!(Stats::from_samples(vec![4, 1, 3, 2]).min_ns, 1);
    }

    #[test]
    fn measure_respects_max_runs() {
        let cfg = Config {
            warmup: Duration::ZERO,
            budget: Duration::from_secs(60),
            max_runs: 7,
        };
        let (answer, stats) = measure(|i: &[u8]| i.len(), b"abc", &cfg);
        assert_eq!(answer, 3);
        assert_eq!(stats.runs, 7);
    }
}
