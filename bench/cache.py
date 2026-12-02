#!/usr/bin/env python3
"""Indexes a previous run.jsonl for cache lookups.

Prints one `key<TAB>row` line per reusable result, where key is
`user|day|src_hash|shim_hash|input_hash|settings` (run-all.sh builds the same key).
Results from dirty/untracked sources and failed builds are never reused.

Usage: cache.py <previous run.jsonl>
"""
import json
import sys


def main():
    sys.stdout.reconfigure(encoding="utf-8", newline="\n")
    with open(sys.argv[1], encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            r = json.loads(line)
            if "settings" not in r or r["status"] == "build_failed":
                continue
            hashes = (r["src_hash"], r["shim_hash"], r["input_hash"])
            if any(h == "untracked" or h.endswith("-dirty") for h in hashes):
                continue
            key = "|".join([r["user"], str(r["day"]), *hashes, r["settings"]])
            sys.stdout.write(f"{key}\t{line}\n")


if __name__ == "__main__":
    main()
