"""Small statistics helpers (no SciPy needed)."""

from __future__ import annotations

import math

Z95 = 1.959963984540054


def wilson(k: int, n: int, z: float = Z95) -> tuple[float, float]:
    """Wilson score interval for a binomial proportion k/n (valid at k = 0 and k = n)."""
    if n == 0:
        return (0.0, 1.0)
    p = k / n
    den = 1 + z * z / n
    centre = (p + z * z / (2 * n)) / den
    half = z * math.sqrt(p * (1 - p) / n + z * z / (4 * n * n)) / den
    return (max(0.0, centre - half), min(1.0, centre + half))


def rate(k: int, n: int) -> dict:
    lo, hi = wilson(k, n)
    return {"k": k, "n": n, "p": k / n if n else 0.0, "ci95": [lo, hi]}


def fmt(r: dict, pct: bool = True) -> str:
    """'12.34 % [11.9, 12.8]' or '2.32e-04 [2.2e-04, 2.4e-04]'."""
    p, (lo, hi) = r["p"], r["ci95"]
    if pct:
        return f"{100 * p:.2f} % [{100 * lo:.2f}, {100 * hi:.2f}]"
    return f"{p:.3e} [{lo:.2e}, {hi:.2e}]"
