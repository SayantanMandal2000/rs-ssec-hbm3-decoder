import random

from rs_ssec import GF16, HBM3_POLY
from rs_ssec.gf16 import field


def test_hbm3_polynomial_is_primitive():
    assert field(HBM3_POLY).primitive


def test_non_primitive_polynomial_detected():
    # x^16 + 1 = (x + 1)^16 is reducible
    assert not GF16(0x10001).primitive


def test_field_axioms_sampled():
    g, rnd = field(), random.Random(0)
    for _ in range(2000):
        a, b, c = (rnd.randrange(1, 1 << 16) for _ in range(3))
        assert g.mul(a, b) == g.mul(b, a)
        assert g.mul(a, g.mul(b, c)) == g.mul(g.mul(a, b), c)
        assert g.mul(a, b ^ c) == g.mul(a, b) ^ g.mul(a, c)
        assert g.mul(a, g.inv(a)) == 1


def test_alpha_order_and_negative_powers():
    g = field()
    assert g.apow(65535) == 1 and g.apow(0) == 1
    for i in range(19):
        assert g.mul(g.apow(i), g.apow(-i)) == 1


def test_constant_matrix_matches_multiplication():
    g, rnd = field(), random.Random(1)
    for c in (g.apow(1), g.apow(2), g.apow(-16), 0x1234):
        rows = g.matrix(c)
        for _ in range(200):
            s = rnd.randrange(1 << 16)
            y = 0
            for j, r in enumerate(rows):
                bit = 0
                for k in r:
                    bit ^= (s >> k) & 1
                y |= bit << j
            assert y == g.mul(s, c)
