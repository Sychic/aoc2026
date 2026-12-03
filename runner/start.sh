#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

docker build --network host -t aoc-bench-runner .
docker rm -f aoc-bench-runner 2>/dev/null || true
docker run -d --name aoc-bench-runner \
  --restart unless-stopped --network host \
  --cap-drop ALL --security-opt no-new-privileges \
  --cpuset-cpus "${BENCH_CPUS:-5,36,109,140}" --cpuset-mems "${BENCH_MEMS:-0}" \
  --memory 16g --pids-limit 4096 \
  -e RUNNER_TOKEN="${RUNNER_TOKEN:-}" \
  -v aoc-bench-runner:/home/runner/state \
  aoc-bench-runner
timeout 60 docker logs -f aoc-bench-runner 2>&1 | sed '/Listening for Jobs/q' || true
docker ps --filter name=aoc-bench-runner --format '{{.Names}}: {{.Status}}'
