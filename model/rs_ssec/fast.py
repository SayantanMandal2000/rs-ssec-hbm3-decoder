"""Vectorised (NumPy) syndrome-domain evaluation for large statistical studies.

Because the code is linear, the syndromes of a received word depend only on the
error pattern, and in the fault-free case every decoder decision depends only on
(S1, S2):

* location i  <=>  S1 != 0  and  log(S2) - log(S1) = i (mod 65535), i < NPOS
* the proposed decoder's check then always passes (S' = 0), so a located
  double error is a *miscorrection* that no d = 3 decoder can detect.

These functions are cross-checked against the full bit-level model in
``tests/test_fast.py``.
"""

from __future__ import annotations

import numpy as np

from .gf16 import HBM3_POLY, ORDER, field


class FastGF:
    def __init__(self, poly: int = HBM3_POLY) -> None:
        g = field(poly)
        self.exp = np.array(g._exp + g._exp, dtype=np.int64)  # doubled: no modulo on add
        log = np.full(1 << 16, -1, dtype=np.int64)
        log[np.array(g._exp)] = np.arange(ORDER)
        self.log = log

    def mul_apow(self, v: np.ndarray, e: np.ndarray) -> np.ndarray:
        """v * alpha^e, elementwise (v may contain zeros)."""
        out = self.exp[(self.log[np.maximum(v, 1)] + (e % ORDER)) % ORDER]
        return np.where(v == 0, 0, out)

    def syndromes_of_errors(self, pos: np.ndarray, val: np.ndarray):
        """pos, val: (n_words, n_err) arrays. Returns S1, S2 (n_words,)."""
        s1 = np.zeros(pos.shape[0], dtype=np.int64)
        s2 = np.zeros(pos.shape[0], dtype=np.int64)
        for j in range(pos.shape[1]):
            s1 ^= self.mul_apow(val[:, j], pos[:, j])
            s2 ^= self.mul_apow(val[:, j], 2 * pos[:, j])
        return s1, s2

    def locate(self, s1: np.ndarray, s2: np.ndarray, npos: int) -> np.ndarray:
        """Position found by the inverse-free search, -1 if none (uncorrectable) or no error."""
        ok = (s1 != 0) & (s2 != 0)
        d = (self.log[np.maximum(s2, 1)] - self.log[np.maximum(s1, 1)]) % ORDER
        return np.where(ok & (d < npos), d, -1)


def miscorrection_probability(n: int = 19, npos: int = 17) -> float:
    """Exact probability that a uniformly random double-symbol error is miscorrected.

    For fixed positions p1 != p2 the map (e1, e2) -> (S1, S2) is a bijection
    (Vandermonde), so the syndrome is uniform over the (2^16 - 1)^2 pairs that
    come from two non-zero values. A searched position i not in {p1, p2} is hit
    by exactly 2^16 - 1 of them, so P(miscorrect | p1, p2) = m / (2^16 - 1) with
    m = number of searched positions outside {p1, p2}.
    """
    from itertools import combinations

    pairs = list(combinations(range(n), 2))
    m = [npos - sum(p < npos for p in pr) for pr in pairs]
    return sum(m) / len(pairs) / ORDER
