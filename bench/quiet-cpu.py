import os
import resource
import subprocess
import sys
import time


def ticks():
    out = {}
    for line in open("/proc/stat"):
        if line.startswith("cpu") and line[3].isdigit():
            name, *v = line.split()
            v = list(map(int, v[:8]))
            out[int(name[3:])] = (sum(v), v[3] + v[4])
    return out


def busy(before, after, cpu):
    return (after[cpu][0] - before[cpu][0]) - (after[cpu][1] - before[cpu][1])


def cores():
    allowed = os.sched_getaffinity(0)
    groups = set()
    for cpu in allowed:
        sibs = set()
        for part in open(f"/sys/devices/system/cpu/cpu{cpu}/topology/thread_siblings_list").read().strip().split(","):
            lo, _, hi = part.partition("-")
            sibs.update(range(int(lo), int(hi or lo) + 1))
        if sibs <= allowed:
            groups.add(tuple(sorted(sibs)))
    return groups


def pick(groups):
    before = ticks()
    time.sleep(0.5)
    after = ticks()
    return min(groups, key=lambda g: max(busy(before, after, c) for c in g))


def run(cmd, group):
    hz = os.sysconf("SC_CLK_TCK")
    start = resource.getrusage(resource.RUSAGE_CHILDREN)
    before = ticks()
    proc = subprocess.run(cmd, stdout=subprocess.PIPE, preexec_fn=lambda: os.sched_setaffinity(0, {group[0]}))
    after = ticks()
    end = resource.getrusage(resource.RUSAGE_CHILDREN)
    own = (end.ru_utime + end.ru_stime - start.ru_utime - start.ru_stime) * hz
    elapsed = after[group[0]][0] - before[group[0]][0]
    others = max(busy(before, after, group[0]) - own, 0) + sum(busy(before, after, c) for c in group[1:])
    return proc, 100 * others / max(elapsed, 1), others > max(2, elapsed / 20)


groups = cores()
for attempt in range(1, 4):
    group = pick(groups)
    proc, noise, disturbed = run(sys.argv[1:], group)
    if proc.returncode or not disturbed:
        break

sys.stdout.buffer.write(proc.stdout)
if proc.returncode == 0:
    print(f"bench_cpu: {group[0]}\nbench_attempts: {attempt}\nbench_noise_pct: {round(noise)}")
sys.exit(proc.returncode)
