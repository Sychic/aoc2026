// Placeholder solution: replace with your own.
// The input has its trailing newline stripped. Parsing belongs in here; it is timed.

pub fn p1(input: &[u8]) -> usize {
    input.split(|&b| b == b'\n').count()
}

pub fn p2(input: &[u8]) -> u64 {
    input.iter().map(|&b| b as u64).sum()
}
