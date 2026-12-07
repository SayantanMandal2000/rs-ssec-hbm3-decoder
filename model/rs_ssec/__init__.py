"""Bit-accurate Python reference model of the RS(19,17) SSEC decoders.

The model mirrors the RTL in ``rtl/`` exactly:

* :mod:`rs_ssec.gf16`    GF(2^16) arithmetic, primitive polynomial 0x1100B
* :mod:`rs_ssec.codec`   systematic encoder, syndromes, packing helpers
* :mod:`rs_ssec.decoder` paper-wise inverse-free decoder and the proposed
  self-checking decoder (Mods 2 and 3, with the syndrome-register fault model)
"""
from .gf16 import GF16, HBM3_POLY
from .codec import RSCode, pack, unpack
from .decoder import Flags, decode_paper, decode_ft, status_word, STATUS_ORDER

__all__ = ["GF16", "HBM3_POLY", "RSCode", "pack", "unpack",
           "Flags", "decode_paper", "decode_ft", "status_word", "STATUS_ORDER"]
__version__ = "1.0.0"
