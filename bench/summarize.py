#!/usr/bin/env python3
"""Renders <out>/run.jsonl and <out>/meta.json into <out>/summary.md.

Usage: summarize.py [out-dir]   (default: results)
"""
import json
import sys
from pathlib import Path

STATUS_CELL = {
    "unimplemented": "—",
    "error": "❌ error",
    "timeout": "⏱️ timeout",
    "build_failed": "🔨 build failed",
}


def fmt_ns(ns):
    if ns < 1_000:
        return f"{ns} ns"
    if ns < 1_000_000:
        return f"{ns / 1e3:.1f} µs"
    if ns < 1_000_000_000:
        return f"{ns / 1e6:.2f} ms"
    return f"{ns / 1e9:.2f} s"


def solve_ns(row):
    """Total time for a fully solved day, or None if part 2 is missing."""
    if row["status"] != "ok" or row["p2_ns"] is None:
        return None
    if row["solve_ns"] is not None:
        return row["solve_ns"]
    return row["p1_ns"] + row["p2_ns"]


def main_table(meta, cells):
    users = meta["users"]
    lines = [
        "| Day | " + " | ".join(f"{u['name']} ({u['lang']})" for u in users) + " |",
        "|---:|" + "---:|" * len(users),
    ]
    totals = {u["name"]: [0, 0] for u in users}

    for day in meta["days"]:
        times = {u["name"]: solve_ns(cells[day, u["name"]])
                 for u in users if (day, u["name"]) in cells}
        complete = [t for t in times.values() if t is not None]
        fastest = min(complete) if len(complete) > 1 else None

        row = []
        for u in users:
            r = cells.get((day, u["name"]))
            t = times.get(u["name"])
            if r is None:
                row.append("—")
            elif t is not None:
                totals[u["name"]][0] += t
                totals[u["name"]][1] += 1
                row.append(f"**{fmt_ns(t)}**" if t == fastest else fmt_ns(t))
            elif r["status"] == "ok":
                row.append(f"{fmt_ns(r['p1_ns'])} (p1 only)")
            else:
                row.append(STATUS_CELL.get(r["status"], r["status"]))
        lines.append(f"| {day} | " + " | ".join(row) + " |")

    total_cells = []
    for u in users:
        total, n = totals[u["name"]]
        total_cells.append(f"{fmt_ns(total)} ({n} {'day' if n == 1 else 'days'})" if n else "—")
    lines.append("| **Total** | " + " | ".join(total_cells) + " |")
    return lines


def breakdown_table(meta, cells):
    lines = [
        "<details><summary>Per-part breakdown (median / min)</summary>",
        "",
        "| Day | User | Part 1 | Part 2 | Runs (p1 / p2) | Parse (not ranked) | Measured at |",
        "|---:|---|---:|---:|---:|---:|---|",
    ]
    for day in meta["days"]:
        for u in meta["users"]:
            r = cells.get((day, u["name"]))
            if r is None or r["status"] != "ok":
                continue
            p1 = f"{fmt_ns(r['p1_ns'])} / {fmt_ns(r['p1_min_ns'])}" if r["p1_min_ns"] is not None else fmt_ns(r["p1_ns"])
            if r["p2_ns"] is None:
                p2 = "—"
            elif r["p2_min_ns"] is not None:
                p2 = f"{fmt_ns(r['p2_ns'])} / {fmt_ns(r['p2_min_ns'])}"
            else:
                p2 = fmt_ns(r["p2_ns"])
            runs = f"{r['p1_runs'] or '?'} / {r['p2_runs'] or '—'}"
            # Rows from before parse steps existed have no parse keys.
            if r.get("parse_ns") is None:
                parse = "—"
            elif r.get("parse_min_ns") is not None:
                parse = f"{fmt_ns(r['parse_ns'])} / {fmt_ns(r['parse_min_ns'])}"
            else:
                parse = fmt_ns(r["parse_ns"])
            lines.append(f"| {day} | {u['name']} | {p1} | {p2} | {runs} | {parse} | `{r['sha'][:7]}` |")
    lines += ["", "</details>"]
    return lines


def main():
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "results")
    meta = json.loads((out / "meta.json").read_text(encoding="utf-8"))
    rows = [json.loads(line)
            for line in (out / "run.jsonl").read_text(encoding="utf-8").splitlines()
            if line.strip()]
    cells = {(r["day"], r["user"]): r for r in rows}

    lines = ["# AoC benchmark", ""]
    if not meta["users"] or not meta["days"]:
        lines.append("Nothing to benchmark yet (no users with a `run.sh`, or no inputs).")
    else:
        lines += main_table(meta, cells)
        lines += ["", "**Bold** = fastest complete solution for the day. "
                      "Totals only include days with both parts solved.", ""]
        lines += breakdown_table(meta, cells)

    lines += [
        "",
        f"<sub>Median of up to {meta['max_runs']} runs per part "
        f"({meta['budget_ms']} ms budget, {meta['warmup_ms']} ms warmup) · "
        f"{meta['cpu']} · {meta['nproc'] or '?'} vCPUs · image {meta['image']} · "
        f"commit `{meta['sha'][:7]}` · {meta['ts']} · "
        f"{meta.get('timed', '?')} timed, {meta.get('reused', 0)} reused from earlier runs</sub>",
        "",
    ]
    (out / "summary.md").write_text("\n".join(lines), encoding="utf-8")


if __name__ == "__main__":
    main()
