#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

docker build --network host -t aoc-bench-runner .
docker stop -t 30 aoc-bench-runner >/dev/null 2>&1 || true
docker rm -f aoc-bench-runner >/dev/null 2>&1 || true
docker run -d --name aoc-bench-runner \
  --restart unless-stopped --network host --init --stop-signal SIGINT \
  --cap-drop ALL --security-opt no-new-privileges \
  --cpuset-cpus "${BENCH_CPUS:-0-51,104-155}" --cpuset-mems "${BENCH_MEMS:-0}" \
  --memory 16g --pids-limit 4096 \
  -e RUNNER_TOKEN="${RUNNER_TOKEN:-}" \
  -v aoc-bench-runner:/home/runner/state \
  aoc-bench-runner
timeout 120 bash -c 'until docker logs aoc-bench-runner 2>&1 | grep -q "Listening for Jobs"; do sleep 2; done' || true
docker logs aoc-bench-runner 2>&1 | tail -n 3
docker ps --filter name=aoc-bench-runner --format '{{.Names}}: {{.Status}}'
