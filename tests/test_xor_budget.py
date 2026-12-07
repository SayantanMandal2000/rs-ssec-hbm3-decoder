import sys

from tbparse import ROOT

sys.path.insert(0, str(ROOT / "scripts"))
from xor_budget import budget  # noqa: E402


def test_structural_xor_budget():
    b = budget(17)
    assert b["blocks"]["syndrome (Horner)"] == (738, 738)
    assert b["blocks"]["constant products"] == (1667, 165)
    assert b["total"] == (2949, 2185)
