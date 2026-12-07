"""Read the vector memories embedded in the self-checking testbenches."""

from __future__ import annotations

import re
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TB = ROOT / "verif" / "tb"
_ASSIGN = re.compile(r"(\w+)_mem\[(\d+)\]\s*=\s*\d+'h([0-9a-fA-F_]+);")


def read_mems(tb_file: str):
    """Return ({mem_name: {index: value}}, {index: trailing comment label})."""
    mems: dict[str, dict[int, int]] = defaultdict(dict)
    labels: dict[int, str] = {}
    for line in (TB / tb_file).read_text().splitlines():
        hits = _ASSIGN.findall(line)
        for name, idx, val in hits:
            mems[name][int(idx)] = int(val.replace("_", ""), 16)
        if hits and "//" in line:
            labels[int(hits[0][1])] = line.split("//", 1)[1].strip()
    return mems, labels
