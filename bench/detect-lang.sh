#!/usr/bin/env bash
# Prints the language of a user directory: rust, haskell, go, js, python, cpp, c or unknown.
# A `.lang` file containing one of those names overrides detection.
# Usage: bench/detect-lang.sh <user-dir>
set -euo pipefail
dir=$1

if [[ -f $dir/.lang ]]; then
  tr -d '[:space:]' < "$dir/.lang"
  echo
  exit 0
fi

# True if any file matching the find expression exists (ignoring build output).
has() {
  [[ -n $(find "$dir" -maxdepth 3 \
    \( -name target -o -name bin -o -name node_modules -o -name dist-newstyle -o -name .stack-work \) -prune \
    -o -type f \( "$@" \) -print -quit) ]]
}

if has -name Cargo.toml; then
  echo rust
elif has -name '*.cabal' -o -name cabal.project -o -name stack.yaml; then
  echo haskell
elif has -name go.mod; then
  echo go
elif has -name package.json -o -name '*.js' -o -name '*.mjs' -o -name '*.ts'; then
  echo js
elif has -name pyproject.toml -o -name '*.py'; then
  echo python
elif has -name '*.cpp' -o -name '*.cc' -o -name '*.cxx'; then
  echo cpp
elif has -name '*.c'; then
  echo c
else
  echo unknown
fi
