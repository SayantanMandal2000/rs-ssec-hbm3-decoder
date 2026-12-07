"""Generated RTL/testbenches in the repo must match what the generators produce."""
import subprocess
import sys

import pytest

from tbparse import ROOT, read_mems

PY = sys.executable
SCRIPTS = ROOT / "scripts"


@pytest.mark.slow
@pytest.mark.parametrize("npos", [17, 19])
def test_cse_bank_is_up_to_date(tmp_path, npos):
    out = tmp_path / f"bank{npos}.v"
    subprocess.run([PY, SCRIPTS / "gen_cse_bank.py", "--npos", str(npos), "--out", out], check=True,
                   capture_output=True)
    assert out.read_text() == (ROOT / "rtl" / f"gf16_cmul_bank_cse_p{npos}.v").read_text()


@pytest.mark.slow
def test_ft_testbench_is_up_to_date():
    gen = subprocess.run([PY, SCRIPTS / "gen_ft_tb.py"], check=True, capture_output=True, text=True).stdout
    assert gen == (ROOT / "tb" / "tb_rs_ssec_decoder_ft.v").read_text()


@pytest.mark.slow
def test_rs29_vectors_are_up_to_date(tmp_path):
    gen = subprocess.run([PY, SCRIPTS / "gen_vectors.py", "--n", "29", "--k", "27"], check=True,
                         capture_output=True, text=True).stdout
    f = tmp_path / "tb_rs_ssec_decoder_29_27.v"
    f.write_text(gen)
    (tmp_path / "x").mkdir()
    import tbparse
    old = tbparse.TB
    try:
        tbparse.TB = tmp_path
        new, _ = read_mems(f.name)
    finally:
        tbparse.TB = old
    committed, _ = read_mems("tb_rs_ssec_decoder_29_27.v")
    assert dict(new) == dict(committed)
