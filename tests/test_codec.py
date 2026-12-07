import random

import pytest

from rs_ssec import RSCode, decode_paper, pack, unpack


@pytest.mark.parametrize("n,k", [(19, 17), (29, 27)])
def test_encoded_words_have_zero_syndromes(n, k):
    code, rnd = RSCode(n, k), random.Random(n)
    for _ in range(50):
        assert code.is_codeword(code.encode([rnd.randrange(1 << 16) for _ in range(k)]))


def test_pack_roundtrip():
    sym = list(range(1, 20))
    assert unpack(pack(sym), 19) == sym


@pytest.mark.parametrize("n,k", [(19, 17), (29, 27)])
def test_every_single_data_symbol_error_is_corrected(n, k):
    code, rnd = RSCode(n, k), random.Random(7)
    for pos in range(k):
        data = [rnd.randrange(1 << 16) for _ in range(k)]
        rx = code.encode(data)
        rx[pos] ^= rnd.randrange(1, 1 << 16)
        out, L = decode_paper(code, rx)
        assert out == data and L == 1 << pos


def test_parity_error_leaves_data_untouched_with_17_way_search():
    code, rnd = RSCode(), random.Random(3)
    data = [rnd.randrange(1 << 16) for _ in range(17)]
    for p in (17, 18):
        rx = code.encode(data)
        rx[p] ^= 0xBEEF
        out, L = decode_paper(code, rx)
        assert out == data and L == 0


def test_hbm3_reference_codewords_are_valid():
    from tbparse import ROOT

    code = RSCode()
    words = [l.split("//")[0].strip() for l in (ROOT / "verif" / "tb" / "data" / "hbm3_codewords.mem").read_text().splitlines()]
    words = [w for w in words if w]
    assert words and all(code.is_codeword(unpack(int(w, 16), 19)) for w in words)
