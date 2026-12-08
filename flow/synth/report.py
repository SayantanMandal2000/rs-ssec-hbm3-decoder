#!/usr/bin/env python3
"""Summarise Yosys runs: cell counts, XOR share, logic depth, flip-flops, transistors, area.

    python3 flow/synth/report.py build/synth/yosys      -> markdown on stdout, summary.csv/json beside it

The structural XOR2 budget (scripts/xor_budget.py) is printed alongside so the
hand-derived counts and the synthesized netlists can be compared directly.
"""

from __future__ import annotations

import csv
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ORDER = ["A_paper", "A_mod1", "FT_original", "FT_proposed"]
STRUCTURAL_NOTE = (
    "structural count of scripts/xor_budget.py: syndrome 738 + products 1,667 or 165 + compare 272 + correction 272, "
    "plus the 738-gate checker syndrome in FT_proposed"
)


def top_module(stat: dict) -> dict:
    mods = stat.get("modules", {})
    if not mods:
        return {}
    # the flattened top is the only (or largest) module
    return max(mods.values(), key=lambda m: m.get("num_cells", 0))


def cell_counts(mod: dict) -> dict[str, int]:
    cells = mod.get("num_cells_by_type", {})
    out: dict[str, int] = {}
    for k, v in cells.items():
        out[k.strip("$_").rstrip("_").upper()] = int(v)
    return out


def parse(run: Path) -> dict:
    r: dict = {"name": run.name}
    sj = run / "stat.json"
    if not sj.exists():
        r["error"] = "no stat.json"
        return r
    mod = top_module(json.loads(sj.read_text()))
    cells = cell_counts(mod)
    r["cells"] = int(mod.get("num_cells", sum(cells.values())))
    r["xor"] = sum(v for k, v in cells.items() if k in ("XOR", "XNOR"))
    r["ff"] = sum(v for k, v in cells.items() if "DFF" in k or k.startswith("SDFF") or k.startswith("ADFF"))
    r["logic"] = r["cells"] - r["ff"]
    txt = (run / "stat.txt").read_text() if (run / "stat.txt").exists() else ""
    m = re.search(r"Estimated number of transistors:\s+(\d+)", txt)
    r["transistors"] = int(m.group(1)) if m else None
    ltp = (run / "ltp.txt").read_text() if (run / "ltp.txt").exists() else ""
    m = re.search(r"length=(\d+)", ltp)
    r["depth"] = int(m.group(1)) if m else None
    lj = run / "stat_lib.json"
    if lj.exists():
        lm = top_module(json.loads(lj.read_text()))
        r["lib_cells"] = int(lm.get("num_cells", 0))
        r["lib_area_um2"] = float(lm.get("area", 0.0)) or None
    log = (run / "yosys.log").read_text(errors="ignore") if (run / "yosys.log").exists() else ""
    d = re.findall(r"Delay\s*=\s*([\d.]+)\s*ps", log)
    r["abc_delay_ps"] = float(d[-1]) if d else None
    return r


def fmt(v, suffix=""):
    if v is None:
        return "–"
    return f"{v:,.0f}{suffix}" if isinstance(v, (int, float)) else str(v)


def main() -> None:
    base = Path(sys.argv[1] if len(sys.argv) > 1 else ROOT / "build/synth/yosys")
    runs = [parse(base / n) for n in ORDER if (base / n).exists()]
    lib = any("lib_area_um2" in r for r in runs)
    L = [
        "## Yosys synthesis (generic gates, flattened)",
        "",
        "| Variant | Cells | XOR/XNOR | Flip-flops | Logic depth | Transistors (CMOS est.) |"
        + (" sky130 cells | sky130 area (µm²) | ABC delay (ps) |" if lib else ""),
        "|---|---:|---:|---:|---:|---:|" + ("---:|---:|---:|" if lib else ""),
    ]
    for r in runs:
        if "error" in r:
            L.append(f"| {r['name']} | {r['error']} |")
            continue
        row = (
            f"| {r['name']} | {fmt(r['cells'])} | {fmt(r['xor'])} | {fmt(r['ff'])} | {fmt(r['depth'])} | "
            f"{fmt(r['transistors'])} |"
        )
        if lib:
            row += f" {fmt(r.get('lib_cells'))} | {fmt(r.get('lib_area_um2'))} | {fmt(r.get('abc_delay_ps'))} |"
        L.append(row)
    L += [
        "",
        "Logic depth = longest path in cells between registers/ports (`ltp -noff`).",
        "Compare with the structural XOR2 budget, paper-wise 2,949 vs proposed 2,185",
        f"({STRUCTURAL_NOTE}). Synthesis re-optimises the XOR networks, so its counts are the real cost.",
    ]
    print("\n".join(L))
    with open(base / "summary.csv", "w", newline="") as fh:
        keys = ["name", "cells", "xor", "ff", "logic", "depth", "transistors", "lib_cells", "lib_area_um2", "abc_delay_ps"]
        w = csv.DictWriter(fh, fieldnames=keys, extrasaction="ignore", lineterminator="\n")
        w.writeheader()
        w.writerows(runs)
    (base / "summary.json").write_text(json.dumps(runs, indent=2) + "\n")


if __name__ == "__main__":
    main()
