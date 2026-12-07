"""GF(2^16) arithmetic with log/antilog tables.

alpha is the root ``x`` of the field polynomial. The default polynomial
0x1100B = x^16 + x^12 + x^3 + x + 1 is primitive, so alpha has order 65535.
"""

from __future__ import annotations

from functools import lru_cache

HBM3_POLY = 0x1100B
ORDER = 65535


class GF16:
    """Field GF(2^16) defined by ``poly`` (17-bit integer, bit 16 set)."""

    def __init__(self, poly: int = HBM3_POLY) -> None:
        if poly >> 16 != 1:
            raise ValueError("poly must be a degree-16 polynomial (bit 16 set)")
        self.poly = poly
        exp = [1]
        for _ in range(ORDER - 1):
            exp.append(self.xtime(exp[-1]))
        self._exp = exp
        self._log = {v: i for i, v in enumerate(exp)}
        #: True when alpha generates all 65535 non-zero elements
        self.primitive = len(self._log) == ORDER

    def xtime(self, a: int) -> int:
        """Multiply by alpha (one left shift with reduction)."""
        a <<= 1
        return a ^ self.poly if a & 0x10000 else a

    def mul(self, a: int, b: int) -> int:
        if a == 0 or b == 0:
            return 0
        return self._exp[(self._log[a] + self._log[b]) % ORDER]

    def inv(self, a: int) -> int:
        if a == 0:
            raise ZeroDivisionError("0 has no inverse in GF(2^16)")
        return self._exp[(-self._log[a]) % ORDER]

    def apow(self, e: int) -> int:
        """alpha ** e (negative exponents allowed)."""
        return self._exp[e % ORDER]

    def log(self, a: int) -> int:
        return self._log[a]

    def matrix(self, c: int) -> list[list[int]]:
        """16x16 binary matrix of y = c * s: row j lists the input bits XORed into output bit j."""
        cols = [self.mul(1 << k, c) for k in range(16)]
        return [[k for k in range(16) if (cols[k] >> j) & 1] for j in range(16)]


@lru_cache(maxsize=4)
def field(poly: int = HBM3_POLY) -> GF16:
    """Cached field instance (building the tables takes ~0.1 s)."""
    return GF16(poly)
