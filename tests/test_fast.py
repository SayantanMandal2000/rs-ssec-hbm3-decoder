"""The vectorised syndrome-domain path must agree with the bit-level model."""

import random

import numpy as np

from rs_ssec import RSCode, decode_ft, decode_paper
from rs_ssec.fast import FastGF, miscorrection_probability


def test_fast_locate_matches_full_model():
    code, fg, rnd = RSCode(), FastGF(), random.Random(11)
    pos, val, words = [], [], []
    for _ in range(400):
        ne = rnd.choice([1, 2])
        ps = rnd.sample(range(19), ne)
        vs = [rnd.randrange(1, 1 << 16) for _ in ps]
        data = [rnd.randrange(1 << 16) for _ in range(17)]
        rx = code.encode(data)
        for p, v in zip(ps, vs):
            rx[p] ^= v
        words.append((rx, data))
        pos.append(ps + [0] * (2 - ne))
        val.append(vs + [0] * (2 - ne))
    s1, s2 = fg.syndromes_of_errors(np.array(pos), np.array(val))
    loc = fg.locate(s1, s2, 17)
    for (rx, _data), li, a, b in zip(words, loc, s1, s2):
        assert code.syndromes(rx) == (a, b)
        _, L = decode_paper(code, rx)
        assert L == (0 if li < 0 else 1 << int(li))
        r = decode_ft(code, rx)
        if li >= 0:
            assert r.flags.verified  # located => check passes (miscorrection if 2 errors)
        else:
            assert r.flags.uncorrectable and not r.flags.verified


def test_miscorrection_formula_limits():
    assert abs(miscorrection_probability(19, 17) - 2601 / 171 / 65535) < 1e-15
    assert miscorrection_probability(19, 19) == 17 / 65535
