#!/usr/bin/env bash
set -euo pipefail
cd /home/runner/actions-runner
state=/home/runner/state
files=(.runner .credentials .credentials_rsaparams)

if [[ ! -f $state/.runner ]]; then
  : "${RUNNER_TOKEN:?RUNNER_TOKEN is required on first start}"
  ./config.sh --unattended --replace \
    --url "${RUNNER_URL:-https://github.com/Sychic/aoc2026}" \
    --token "$RUNNER_TOKEN" \
    --name "${RUNNER_NAME:-aoc-bench}" \
    --work _work
  for f in "${files[@]}"; do mv "$f" "$state/"; done
fi

for f in "${files[@]}"; do ln -sf "$state/$f" "$f"; done
exec ./run.sh
