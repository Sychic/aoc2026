#!/usr/bin/env bash
# Untimed. Must leave everything run.sh needs inside this directory; target/ is
# not shipped to the benchmark machine, so the binary is copied into bin/.
set -euo pipefail
cargo build --release
mkdir -p bin
cp target/release/aoc bin/ 2>/dev/null || cp target/release/aoc.exe bin/
