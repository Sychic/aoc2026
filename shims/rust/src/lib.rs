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
///     2 => (day2::p1),                          // part 2 not solved yet
///     3 => parse day3::parse => (day3::p1, day3::p2),
/// }
/// ```
///
/// Without `parse`, each part is any `Fn(&[u8]) -> impl Display`.
///
/// With `parse`, the parser is any `Fn(&[u8]) -> T` (`T` may borrow from the
/// input), and each part takes `&T` or `&mut T`. The parser runs again before
/// every timed part run, outside the timer, so parts may modify the data.
/// Parse time is reported separately and is not part of `solve_ns`.
#[macro_export]
macro_rules! main {
    ($($day:literal => $(parse $parse:expr =>)? ($p1:expr $(, $p2:expr)?)),* $(,)?) => {
        fn main() {
            let day = $crate::day_arg();
            match day {
                $($day => $crate::__run!(day, [$($parse)?] $p1 $(, $p2)?),)*
                _ => ::std::process::exit($crate::EXIT_UNIMPLEMENTED),
            }
        }
    };
}

#[doc(hidden)]
#[macro_export]
macro_rules! __run {
    ($day:expr, [] $p1:expr) => {
        $crate::run_p1($day, $p1)
    };
    ($day:expr, [] $p1:expr, $p2:expr) => {
        $crate::run($day, $p1, $p2)
    };
    ($day:expr, [$parse:expr] $p1:expr) => {
        $crate::run_parsed_p1($day, $parse, $p1)
    };
    ($day:expr, [$parse:expr] $p1:expr, $p2:expr) => {
        $crate::run_parsed($day, $parse, $p1, $p2)
    };
}

/// A part that takes parsed data: implemented for `Fn(&T) -> R` and
/// `Fn(&mut T) -> R`. `Marker` only tells the two apart and is inferred.
pub trait Part<T, R, Marker> {
    fn call(&self, data: &mut T) -> R;
}

#[doc(hidden)]
pub struct ByRef;
#[doc(hidden)]
pub struct ByMut;

impl<T, R, F: Fn(&T) -> R> Part<T, R, ByRef> for F {
    fn call(&self, data: &mut T) -> R {
        self(&*data)
    }
}

impl<T, R, F: Fn(&mut T) -> R> Part<T, R, ByMut> for F {
    fn call(&self, data: &mut T) -> R {
        self(data)
    }
}

/// Benchmarks both parts of `day` on the raw input and prints the results.
pub fn run<A: Display, B: Display>(
    day: u32,
    p1: impl Fn(&[u8]) -> A,
    p2: impl Fn(&[u8]) -> B,
) {
    let input = read_input(day);
    let cfg = Config::from_env();
    let r1 = measure_raw(&cfg, input, p1);
    let r2 = measure_raw(&cfg, input, p2);
    report(None, &[r1, r2]);
}

/// Benchmarks part 1 only, for days where part 2 isn't solved yet.
pub fn run_p1<A: Display>(day: u32, p1: impl Fn(&[u8]) -> A) {
    let input = read_input(day);
    let cfg = Config::from_env();
    let r1 = measure_raw(&cfg, input, p1);
    report(None, &[r1]);
}

/// Benchmarks both parts of `day` on the output of `parse`.
pub fn run_parsed<T, A: Display, B: Display, M1, M2>(
    day: u32,
    parse: impl Fn(&'static [u8]) -> T,
    p1: impl Part<T, A, M1>,
    p2: impl Part<T, B, M2>,
) {
    let input = read_input(day);
    let cfg = Config::from_env();
    let ps = measure_parse(&cfg, input, &parse);
    let r1 = measure_parsed(&cfg, input, &parse, p1);
    let r2 = measure_parsed(&cfg, input, &parse, p2);
    report(Some(&ps), &[r1, r2]);
}

/// Like [`run_parsed`], for days where part 2 isn't solved yet.
pub fn run_parsed_p1<T, A: Display, M1>(
    day: u32,
    parse: impl Fn(&'static [u8]) -> T,
    p1: impl Part<T, A, M1>,
) {
    let input = read_input(day);
    let cfg = Config::from_env();
    let ps = measure_parse(&cfg, input, &parse);
    let r1 = measure_parsed(&cfg, input, &parse, p1);
    report(Some(&ps), &[r1]);
}

fn report(parse: Option<&Stats>, parts: &[(String, Stats)]) {
    for (i, (answer, _)) in parts.iter().enumerate() {
        println!("p{}: {answer}", i + 1);
    }
    for (i, (_, s)) in parts.iter().enumerate() {
        println!("p{}_ns: {}", i + 1, s.median_ns);
    }
    if parts.len() == 2 {
        println!("solve_ns: {}", parts[0].1.median_ns + parts[1].1.median_ns);
    }
    for (i, (_, s)) in parts.iter().enumerate() {
        println!("p{}_min_ns: {}", i + 1, s.min_ns);
    }
    for (i, (_, s)) in parts.iter().enumerate() {
        println!("p{}_runs: {}", i + 1, s.runs);
    }
    if let Some(s) = parse {
        println!("parse_ns: {}", s.median_ns);
        println!("parse_min_ns: {}", s.min_ns);
        println!("parse_runs: {}", s.runs);
    }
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
/// and strips one trailing newline. Leaked so parsed data can borrow from it.
fn read_input(day: u32) -> &'static [u8] {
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
    Box::leak(input.into_boxed_slice())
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

/// Times one call of `f`. black_box forces the result to exist before the
/// timer is read.
#[inline(always)]
fn time<R>(f: impl FnOnce() -> R) -> (R, Duration) {
    let start = Instant::now();
    let result = black_box(f());
    (result, start.elapsed())
}

fn measure_raw<R: Display>(cfg: &Config, input: &[u8], f: impl Fn(&[u8]) -> R) -> (String, Stats) {
    let (answer, stats) = measure(cfg, || time(|| f(black_box(input))));
    (answer.to_string(), stats)
}

fn measure_parse<T>(cfg: &Config, input: &'static [u8], parse: &impl Fn(&'static [u8]) -> T) -> Stats {
    measure(cfg, || time(|| parse(black_box(input)))).1
}

fn measure_parsed<T, R: Display, M>(
    cfg: &Config,
    input: &'static [u8],
    parse: &impl Fn(&'static [u8]) -> T,
    part: impl Part<T, R, M>,
) -> (String, Stats) {
    let (answer, stats) = measure(cfg, || {
        // Fresh data for every run, so parts may modify it. Parsing and
        // dropping the data both happen outside the timed region.
        let mut data = parse(input);
        let sample = time(|| part.call(black_box(&mut data)));
        drop(data);
        sample
    });
    (answer.to_string(), stats)
}

/// Runs warmup and timed runs. `sample` performs one run and returns its result
/// and the timed duration; any setup it does outside its timer is not counted.
fn measure<R>(cfg: &Config, mut sample: impl FnMut() -> (R, Duration)) -> (R, Stats) {
    // The first call doubles as warmup and provides the answer we print.
    let warmup_start = Instant::now();
    let (answer, _) = sample();
    while warmup_start.elapsed() < cfg.warmup {
        drop(sample());
    }

    let mut samples = Vec::with_capacity(cfg.max_runs.min(100_000));
    let bench_start = Instant::now();
    loop {
        let (result, elapsed) = sample();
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

    fn cfg(max_runs: usize) -> Config {
        Config { warmup: Duration::ZERO, budget: Duration::from_secs(60), max_runs }
    }

    #[test]
    fn median_odd_and_even() {
        assert_eq!(Stats::from_samples(vec![5, 1, 3]).median_ns, 3);
        assert_eq!(Stats::from_samples(vec![4, 1, 3, 2]).median_ns, 2);
        assert_eq!(Stats::from_samples(vec![4, 1, 3, 2]).min_ns, 1);
    }

    #[test]
    fn measure_respects_max_runs() {
        let (answer, stats) = measure_raw(&cfg(7), b"abc", |i: &[u8]| i.len());
        assert_eq!(answer, "3");
        assert_eq!(stats.runs, 7);
    }

    fn parse(input: &[u8]) -> Vec<&str> {
        std::str::from_utf8(input).unwrap().lines().collect()
    }

    fn count(v: &Vec<&str>) -> usize {
        v.len()
    }

    fn drain(v: &mut Vec<&str>) -> usize {
        // Every run must see freshly parsed data, not what the last run left.
        assert_eq!(v.len(), 3);
        v.drain(..).count()
    }

    #[test]
    fn parsed_parts_by_ref_and_mut() {
        let input: &'static [u8] = b"a\nb\nc";
        let (a, _) = measure_parsed(&cfg(5), input, &parse, count);
        let (b, s) = measure_parsed(&cfg(5), input, &parse, drain);
        assert_eq!(a, "3");
        assert_eq!(b, "3");
        assert_eq!(s.runs, 5);
    }
}
