#!/usr/bin/env bash
set -euo pipefail
cargo build --release
mkdir -p bin
cp target/release/aoc bin/ 2>/dev/null || cp target/release/aoc.exe bin/
