#!/usr/bin/env python3
"""Writes puzzle inputs from repository secrets to inputs/<day>.txt.

Reads all secrets as JSON from $SECRETS (`${{ toJSON(secrets) }}`):
  INPUT_<day>     the input as plain text
  INPUT_<day>_GZ  the input gzipped then base64-encoded, for inputs over the 48 KB secret limit

Inputs are normalised to LF line endings with exactly one trailing newline, so
the same secret always produces the same file (and the same cache key).

Usage: write-inputs.py [out-dir]   (default: inputs)
"""
import base64
import gzip
import json
import os
import re
import sys
from pathlib import Path


def main():
    secrets = json.loads(os.environ.get("SECRETS") or "{}")
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "inputs")
    out.mkdir(parents=True, exist_ok=True)

    days = []
    for name, value in secrets.items():
        m = re.fullmatch(r"INPUT_(\d+)(_GZ)?", name)
        if not m:
            continue
        day = int(m.group(1))
        text = gzip.decompress(base64.b64decode(value)).decode("utf-8") if m.group(2) else value
        text = text.replace("\r\n", "\n").rstrip("\n") + "\n"
        (out / f"{day}.txt").write_text(text, encoding="utf-8", newline="")
        days.append(day)

    print(f"wrote inputs for days: {', '.join(map(str, sorted(days))) or 'none'}")


if __name__ == "__main__":
    main()
