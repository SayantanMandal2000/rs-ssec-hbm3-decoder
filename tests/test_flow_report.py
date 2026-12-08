"""The Yosys report parser and the synthesis variant list (flow/synth)."""

import json
import subprocess
import sys

from tbparse import ROOT


def _fake_run(d, cells, ff, depth):
    d.mkdir(parents=True)
    by_type = {"$_XOR_": cells // 2, "$_AND_": cells // 2 - ff, "$_DFF_PN0_": ff}
    (d / "stat.json").write_text(json.dumps({"modules": {"\\top": {"num_cells": cells, "num_cells_by_type": by_type}}}))
    (d / "stat.txt").write_text("   Estimated number of transistors:      4321\n")
    (d / "ltp.txt").write_text(f"Longest topological path in top (length={depth}):\n")


def test_report_parses_yosys_outputs(tmp_path):
    _fake_run(tmp_path / "A_paper", 1000, 0, 19)
    _fake_run(tmp_path / "FT_proposed", 2000, 600, 17)
    out = subprocess.run([sys.executable, ROOT / "flow/synth/report.py", tmp_path], check=True, capture_output=True, text=True)
    assert "| A_paper | 1,000 | 500 | 0 | 19 | 4,321 |" in out.stdout
    assert "| FT_proposed | 2,000 | 1,000 | 600 | 17 | 4,321 |" in out.stdout
    rows = json.loads((tmp_path / "summary.json").read_text())
    assert [r["name"] for r in rows] == ["A_paper", "FT_proposed"]


def test_yosys_variants_match_vivado_runs():
    yosys = [
        line.split()[0]
        for line in (ROOT / "flow/synth/variants.txt").read_text().splitlines()
        if line.strip() and not line.startswith("#")
    ]
    vivado = (ROOT / "syn/vivado/synth_compare.tcl").read_text()
    assert yosys == ["A_paper", "A_mod1", "FT_original", "FT_proposed"]
    assert all(f"{{{v} " in vivado for v in yosys)
