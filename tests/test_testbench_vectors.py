"""The model must reproduce every expected value stored in the testbenches."""
import pytest

from rs_ssec import RSCode, decode_ft, decode_paper, status_word, unpack
from tbparse import read_mems


@pytest.mark.parametrize("tb,n,k", [("tb_rs_ssec_decoder.v", 19, 17),
                                    ("tb_rs_ssec_decoder_29_27.v", 29, 27)])
def test_paper_wise_vectors(tb, n, k):
    code = RSCode(n, k)
    m, labels = read_mems(tb)
    assert len(m["rx"]) >= 100
    for i, rx in m["rx"].items():
        out, L = decode_paper(code, unpack(rx, n))
        assert sum(v << 16 * j for j, v in enumerate(out)) == m["exp"][i], f"data, vector {i}"
        if "expL" in m:                      # generated testbenches store L
            want = m["expL"][i]
        else:                                # original testbench: L follows from the label
            lab = labels[i]
            pos = int(lab.rsplit(" ", 1)[1]) if lab.startswith("error at symbol") else None
            want = 1 << pos if pos is not None and pos < k else 0
        assert L == want, f"L, vector {i}"


@pytest.fixture(scope="module")
def ft_vectors():
    return read_mems("tb_rs_ssec_decoder_ft.v")


def test_ft_vector_count(ft_vectors):
    m, _ = ft_vectors
    assert len(m["rx"]) == 584


@pytest.mark.parametrize("who,check", [("d", True), ("r", False)])
def test_fault_tolerant_vectors(ft_vectors, who, check):
    code = RSCode()
    m, _ = ft_vectors
    for i, rx in m["rx"].items():
        inj = m["inj"][i]
        r = decode_ft(code, unpack(rx, 19), check=check,
                      inj_en=bool(inj >> 33 & 1), inj_persistent=bool(inj >> 32 & 1),
                      inj_mask=inj & 0xFFFFFFFF)
        assert status_word(r) == m[f"{who}st"][i], f"{who} status, vector {i}"
        assert r.data == m[f"{who}dat"][i], f"{who} data, vector {i}"
