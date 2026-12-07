"""Systematic RS(n, k) code with generator roots alpha and alpha^2.

Symbol i of a word is bits [16*i+15 : 16*i]. Data symbols are 0..k-1, the two
parity symbols are k and k+1, matching the RTL packing.
"""

from __future__ import annotations

from dataclasses import dataclass
from dataclasses import field as dc_field
from typing import Sequence

from .gf16 import GF16, HBM3_POLY, field


def pack(sym: Sequence[int]) -> int:
    return sum((v & 0xFFFF) << (16 * i) for i, v in enumerate(sym))


def unpack(word: int, n: int) -> list[int]:
    return [(word >> (16 * i)) & 0xFFFF for i in range(n)]


@dataclass
class RSCode:
    n: int = 19
    k: int = 17
    poly: int = HBM3_POLY
    gf: GF16 = dc_field(init=False, repr=False)

    def __post_init__(self) -> None:
        if self.n - self.k != 2:
            raise ValueError("SSEC code needs exactly two parity symbols")
        self.gf = field(self.poly)

    def syndromes(self, sym: Sequence[int]) -> tuple[int, int]:
        """S1 = r(alpha), S2 = r(alpha^2)."""
        mul, apow = self.gf.mul, self.gf.apow
        s1 = s2 = 0
        for i, v in enumerate(sym):
            s1 ^= mul(v, apow(i))
            s2 ^= mul(v, apow(2 * i))
        return s1, s2

    def encode(self, data: Sequence[int]) -> list[int]:
        """Append parity p0 (position k) and p1 (position k+1) so that S1 = S2 = 0."""
        if len(data) != self.k:
            raise ValueError(f"expected {self.k} data symbols")
        g = self.gf
        s1, s2 = self.syndromes(data)
        a, b = g.apow(self.k), g.apow(self.k + 1)
        c, d = g.apow(2 * self.k), g.apow(2 * self.k + 2)
        di = g.inv(g.mul(a, d) ^ g.mul(b, c))
        p0 = g.mul(di, g.mul(d, s1) ^ g.mul(b, s2))
        p1 = g.mul(di, g.mul(a, s2) ^ g.mul(c, s1))
        return list(data) + [p0, p1]

    def is_codeword(self, sym: Sequence[int]) -> bool:
        return self.syndromes(sym) == (0, 0)
