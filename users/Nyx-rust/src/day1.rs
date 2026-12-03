mod original {
#[inline(always)]
fn count(input: &[u32]) -> [u16; 1000] {
    let mut counts = [0u16; 1000];
    for &id in input { unsafe { *counts.get_unchecked_mut(id as usize) += 1; } }
    counts
}
#[inline(always)]
fn insert(best: &mut [u32; 3], x: u32) {
    if x > best[0] { best[2] = best[1]; best[1] = best[0]; best[0] = x; }
    else if x > best[1] { best[2] = best[1]; best[1] = x; }
    else if x > best[2] { best[2] = x; }
}
pub(super) fn p1(input: &[u32]) -> u32 {
    let counts = count(input);
    let mut best = [0u32; 3];
    for (id, &count) in counts.iter().enumerate() {
        if (count as u32) <= (best[2] >> 10) { continue; }
        insert(&mut best, ((count as u32) << 10) | id as u32);
    }
    (best[0] & 1023) * (best[1] & 1023) * (best[2] & 1023)
}
pub(super) fn p2(input: &[u32]) -> u32 {
    let counts = count(input);
    let mut best = [0u32; 3];
    for (id, &count) in counts.iter().enumerate() {
        let x = !(((count.wrapping_sub(1) as u32) << 10) | id as u32);
        if x <= best[2] { continue; }
        insert(&mut best, x);
    }
    (!best[0] & 1023) * (!best[1] & 1023) * (!best[2] & 1023)
}
}

fn parse(input: &[u8]) -> Vec<u32> {
    input.chunks(4).map(|b| {
        (b[0] - b'0') as u32 * 100 + (b[1] - b'0') as u32 * 10 + (b[2] - b'0') as u32
    }).collect()
}

pub fn p1(input: &[u8]) -> u32 { original::p1(&parse(input)) }
pub fn p2(input: &[u8]) -> u32 { original::p2(&parse(input)) }
