#!/usr/bin/env python3
"""Structural XOR2 budget of the paper-wise and proposed datapaths (before synthesis).

Counts two-input XOR gates block by block, from the constant matrices of the
field and the generated CSE netlists:
  syndrome (Horner)   18 steps x (alpha-multiply + 16) for S1, same with alpha^2 for S2
  constant products   sum over constants of (row weight - 1), or the shared CSE netlist
  location compare    NPOS cells x 16   (S1*alpha^i xor S2)
  correction          NPOS symbols x 16 (gated magnitude xor received symbol)
  checker syndrome    a second Horner block on the corrected word (proposed only)
NOR/AND/OR gates and registers are not included.
Usage: python3 scripts/xor_budget.py [--npos 17]
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "model"))
from rs_ssec.gf16 import field  # noqa: E402


def matrix_xor(g, c: int) -> int:
    return sum(max(0, len(r) - 1) for r in g.matrix(c))


def budget(npos: int = 17, n: int = 19) -> dict:
    g = field()
    horner = (n - 1) * (matrix_xor(g, g.apow(1)) + 16) + (n - 1) * (matrix_xor(g, g.apow(2)) + 16)
    indep = sum(matrix_xor(g, g.apow(i)) + matrix_xor(g, g.apow(-i)) for i in range(npos))
    hdr = (ROOT / "rtl" / f"gf16_cmul_bank_cse_p{npos}.v").read_text()
    shared = int(re.search(r"shared CSE network (\d+)", hdr).group(1))
    assert int(re.search(r"independent multipliers (\d+)", hdr).group(1)) == indep, "generator/model disagree"
    blocks = {
        "syndrome (Horner)": (horner, horner),
        "constant products": (indep, shared),
        "location compare": (16 * npos, 16 * npos),
        "correction": (16 * npos, 16 * npos),
        "checker syndrome (Mod 2)": (0, horner),
    }
    total = tuple(sum(v[i] for v in blocks.values()) for i in (0, 1))
    return {"blocks": blocks, "total": total}


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--npos", type=int, default=17, choices=(17, 19))
    b = budget(ap.parse_args().npos)
    print("| Block | Paper-wise | Proposed |\n|---|---:|---:|")
    for k, (p, q) in b["blocks"].items():
        print(f"| {k} | {p:,} | {q:,} |")
    p, q = b["total"]
    print(f"| **Total** | **{p:,}** | **{q:,}** ({100 * (q - p) / p:+.1f} %) |")


if __name__ == "__main__":
    main()
