"""Properties behind the detection guarantee (docs/theory.md), checked on the model."""

import random

import pytest

from rs_ssec import Fault, RSCode, decode_ft, pack


def words(n, seed):
    code, rnd = RSCode(), random.Random(seed)
    for _ in range(n):
        data = [rnd.randrange(1 << 16) for _ in range(17)]
        rx = code.encode(data)
        if rnd.random() < 0.7:  # at most one data-symbol error
            rx[rnd.randrange(17)] ^= rnd.randrange(1, 1 << 16)
        yield code, rx, pack(data)


def test_rtl_port_and_fault_object_are_equivalent():
    for code, rx, _ in words(50, 1):
        for pers in (False, True):
            a = decode_ft(code, rx, inj_en=True, inj_persistent=pers, inj_mask=0x1234ABCD)
            b = decode_ft(code, rx, faults=[Fault("syndrome", 0x1234ABCD, pers)])
            assert a == b


@pytest.mark.parametrize("bit", range(32))
def test_single_bit_syndrome_upset_never_corrupts_silently(bit):
    """Theorem 2: with <= 1 symbol error, a transient syndrome upset is detected and recovered."""
    for code, rx, data in words(40, bit):
        r = decode_ft(code, rx, faults=[Fault("syndrome", 1 << bit)])
        assert r.flags.fault_detected and r.flags.recovered and r.data == data


def test_any_syndrome_mask_never_corrupts_silently():
    rnd = random.Random(5)
    for code, rx, data in words(400, 6):
        m = rnd.randrange(1, 1 << 32)
        for pers in (False, True):
            r = decode_ft(code, rx, faults=[Fault("syndrome", m, pers)])
            assert not (r.flags.verified and r.data != data)  # no SDC
            if not pers:
                assert r.flags.verified and r.data == data  # transient always recovered


@pytest.mark.parametrize("site,width", [("corrected", 304), ("claim", 2)])
def test_register_upsets_detected(site, width):
    rnd = random.Random(width)
    for code, rx, data in words(200, 9):
        r = decode_ft(code, rx, faults=[Fault(site, 1 << rnd.randrange(width))])
        assert r.flags.fault_detected or r.data == data
        assert r.flags.verified and r.data == data  # transient: recovered


def test_location_upset_does_not_touch_data():
    rnd = random.Random(3)
    for code, rx, data in words(100, 4):
        r = decode_ft(code, rx, faults=[Fault("location", 1 << rnd.randrange(17))])
        assert r.data == data and r.flags.verified and not r.flags.fault_detected


def test_unknown_site_rejected():
    with pytest.raises(ValueError):
        Fault("nowhere", 1)
