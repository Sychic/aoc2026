use std::arch::x86_64::*;

// u8 FOR COLORS because byte wise simd (good enough for 0..5)
// usize FOR INDEXING SLICES because rust
// u32 FOR DISTNACE because 32 bit arithmetic is faster than 64 bit
pub fn p1(input: &[u8]) -> u32 {
    let len = input.len();
    let ptr = input.as_ptr();
    let mut rises = 0u32;
    let mut i = 0;
    let last_color = unsafe {
        // tricky fucked up bullshit 
        // skip decode step 1
        let o = _mm_set1_epi8(b'o' as i8);
        let y = _mm_set1_epi8(b'y' as i8);
        let g = _mm_set1_epi8(b'g' as i8);
        let b = _mm_set1_epi8(b'b' as i8);
        let v = _mm_set1_epi8(b'v' as i8);
        // broadcast 0 to all bytes
        let zero = _mm_setzero_si128();
        // keeping track (decode, 16 at once):
            // 0xff for each byte if raw == color else 0
            // and with the color's number
            // or them together
        // cloushure
        let decode = |raw: __m128i| _mm_or_si128(_mm_or_si128(_mm_and_si128(_mm_cmpeq_epi8(raw, o),_mm_set1_epi8(1)),_mm_and_si128(_mm_cmpeq_epi8(raw, y),_mm_set1_epi8(2))),_mm_or_si128(_mm_or_si128(_mm_and_si128(_mm_cmpeq_epi8(raw, g),_mm_set1_epi8(3)),_mm_and_si128(_mm_cmpeq_epi8(raw, b),_mm_set1_epi8(4))),_mm_and_si128(_mm_cmpeq_epi8(raw, v),_mm_set1_epi8(5))));

        // nskip decode step 2
        let mut last = zero;
        let mut counts = zero;
        while i + 16 <= len {
            // load 16 raw bytes, decode
            let next = decode(_mm_loadu_si128(ptr.add(i) as *const __m128i));
            // prev = next shifted up 8b w/ last block final byte shift pos 0
            // (replaces the overlap)
            let prev = _mm_or_si128(_mm_slli_si128(next,1), _mm_srli_si128(last,15));
            // keeping track:
                // 0xff = -1 for each byte if next > prev else 0
                // subtract it so each byte counts its own rises
            counts = _mm_sub_epi8(counts, _mm_cmpgt_epi8(next, prev));
            last = next;
            i += 16;
        }
        // remaining <16 pairs: redo the final 16 bytes (overlaps what we already counted)
        let next = decode(_mm_loadu_si128(ptr.add(len - 16) as *const __m128i));
        // prev = next shifted up 8b, lane 0 is never a new lane so nothing to shift in
        let prev = _mm_slli_si128(next, 1);
        // keeping track:
            // only lanes >= 16-remaining are new, lane index > 15-remaining makes that mask
            // and it into the rise mask so old lanes don't count twice
        let fresh = _mm_cmpgt_epi8(_mm_setr_epi8(0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15), _mm_set1_epi8((15 - (len - i)) as i8));
        counts = _mm_sub_epi8(counts, _mm_and_si128(_mm_cmpgt_epi8(next, prev), fresh));
        // sum each group of 8 bytes (sad), have to extract the two 64b sums from the 128b sum
        let sums = _mm_sad_epu8(counts, zero);
        // keeping track:
            // cvtsil extracts the lower count
            // srli shifts register by 8bytes to move upper to lower
        rises += _mm_cvtsi128_si64(sums) as u32 + _mm_cvtsi128_si64(_mm_srli_si128(sums, 8)) as u32;
        // last color = top byte of the final block (extract the top 16b, drop the low byte)
        (_mm_extract_epi16(next, 7) >> 8) as u32
    };
    // return 6*(len-rises)+last
    6*(len as u32 -rises)+last_color
}

pub fn p2(input: &[u8]) -> u32 {
    let base = 6 * (input.len() as u32 - 1);
    if input.len() >= 16 {
        let first = unsafe {
            _mm_loadu_si128(input.as_ptr() as *const __m128i)
        };
        let orange = unsafe {
            _mm_set1_epi8(b'o' as i8)
        };
        if unsafe {
            _mm_movemask_epi8(_mm_cmpeq_epi8(first, orange))
        } != 0 {
            return base + 1;
        }
    } else if input.contains(&b'o') {
        return base + 1;
    }
    let mut seen = 0u8;
    for &c in input {
        seen |= (c == b'o') as u8 | ((c == b'y') as u8) << 1 | ((c == b'g') as u8) << 2 | ((c == b'b') as u8) << 3 | ((c == b'v') as u8) << 4;
    }
    base + seen.trailing_zeros().min(5) + 1
}

