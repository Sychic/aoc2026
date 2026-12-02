#!/usr/bin/env bash
# Untimed. Must leave everything run.sh needs inside this directory; dist-newstyle/
# is not shipped to the benchmark machine, so the binary is copied into bin/.
set -euo pipefail
cabal build exe:aoc
mkdir -p bin
cp "$(cabal list-bin exe:aoc)" bin/
