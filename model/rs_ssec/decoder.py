"""Paper-wise inverse-free decoder and the proposed self-checking decoder.

Paper-wise (Kwon et al., IEEE TVLSI 2026): for every candidate position i
    l_i = NOR(S1 * alpha^i xor S2),   e_i = l_i * S1 * alpha^-i
and the gated magnitudes are XORed into the received word. Purely
combinational, no inverse.

Proposed (``decode_ft``): same core, plus
    Mod 2  recompute S' of the corrected word; consistent = (S' == 0) xor ue
    Mod 3  if inconsistent, or uncorrectable on the first attempt, clear the
           state and decode once more.
The fault model is the RTL's verification port: ``inj_mask`` (S1 in the upper
16 bits, S2 in the lower 16) is XORed into the syndrome register, on the first
attempt only (transient) or on both attempts (persistent).
"""
from __future__ import annotations

from dataclasses import dataclass, asdict
from typing import Sequence

from .codec import RSCode, pack

STATUS_ORDER = ("verified", "no_error", "corrected", "uncorrectable",
                "fault_detected", "recovered", "recovery_fail")
NO_POSITION = 31


@dataclass(frozen=True)
class Flags:
    verified: bool
    no_error: bool
    corrected: bool
    uncorrectable: bool
    fault_detected: bool
    recovered: bool
    recovery_fail: bool


@dataclass(frozen=True)
class FTResult:
    flags: Flags
    position: int          # error position, 31 = none
    latency: int           # clocks from accept to out_valid (4 or 8)
    data: int              # packed corrected data symbols 0..k-1
    location: int          # one-hot location vector out_L
    attempts: int          # 1 or 2


def _core(code: RSCode, sym: list[int], s1: int, s2: int, npos: int):
    g = code.gf
    l_raw = [g.mul(s1, g.apow(i)) == s2 for i in range(npos)]
    L = [l_raw[i] and s1 != 0 for i in range(npos)]
    cor = list(sym)
    for i in range(npos):
        if l_raw[i]:
            cor[i] ^= g.mul(s1, g.apow(-i))
    return cor, L


def decode_paper(code: RSCode, sym: Sequence[int], npos: int | None = None):
    """Paper-wise decoder. Returns (corrected data symbols, one-hot L as int)."""
    npos = code.k if npos is None else npos
    s1, s2 = code.syndromes(sym)
    cor, L = _core(code, list(sym), s1, s2, npos)
    return cor[:code.k], sum(1 << i for i, b in enumerate(L) if b)


def decode_ft(code: RSCode, sym: Sequence[int], *, check: bool = True, npos: int | None = None,
              inj_en: bool = False, inj_persistent: bool = False, inj_mask: int = 0) -> FTResult:
    """Model of ``rs_ssec_decoder_ft`` (ENABLE_CHECK = ``check``)."""
    npos = code.k if npos is None else npos
    sym = list(sym)
    attempt, fault_seen = 0, False
    while True:
        s1, s2 = code.syndromes(sym)
        if inj_en and (attempt == 0 or inj_persistent):
            s1 ^= (inj_mask >> 16) & 0xFFFF
            s2 ^= inj_mask & 0xFFFF
        cor, L = _core(code, sym, s1, s2, npos)
        ne = (s1 | s2) == 0
        ue = not ne and not any(L)
        sp_zero = code.syndromes(cor) == (0, 0)
        consistent = True if not check else ((not sp_zero) if ue else sp_zero)
        if check and attempt == 0 and (not consistent or ue):
            fault_seen = not consistent
            attempt = 1
            continue
        final_ok = consistent and not ue
        flags = Flags(
            verified=final_ok,
            no_error=final_ok and ne,
            corrected=final_ok and not ne,
            uncorrectable=consistent and ue,
            fault_detected=fault_seen or not consistent or (final_ok and attempt == 1),
            recovered=final_ok and attempt == 1,
            recovery_fail=not consistent,
        )
        pos = next((i for i in range(npos) if L[i]), NO_POSITION)
        return FTResult(flags, pos, 8 if attempt else 4, pack(cor[:code.k]),
                        sum(1 << i for i, b in enumerate(L) if b), attempt + 1)


def status_word(r: FTResult) -> int:
    """16-bit status used by the generated testbench: {7 flags, pos[4:0], latency[3:0]}."""
    v = 0
    d = asdict(r.flags)
    for f in STATUS_ORDER:
        v = (v << 1) | int(d[f])
    return (v << 9) | (r.position << 4) | r.latency
