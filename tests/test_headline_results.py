"""Headline numbers quoted in the README and the paper."""

from collections import Counter

import pytest

from rs_ssec import RSCode, decode_ft, unpack
from tbparse import read_mems


def classify(r, data):
    ok = r.data == data
    if r.flags.verified:
        return "verified_correct" if ok else "silent_wrong"
    return "flagged_data_ok" if ok else "flagged_data_wrong"


@pytest.fixture(scope="module")
def outcomes():
    code = RSCode()
    m, labels = read_mems("tb_rs_ssec_decoder_ft.v")
    res = {"dut": [], "ref": []}
    for i, rx in m["rx"].items():
        inj = m["inj"][i]
        kw = dict(inj_en=bool(inj >> 33 & 1), inj_persistent=bool(inj >> 32 & 1), inj_mask=inj & 0xFFFFFFFF)
        for name, chk in (("dut", True), ("ref", False)):
            res[name].append((labels.get(i, ""), decode_ft(code, unpack(rx, 19), check=chk, **kw), m["dat"][i]))
    return res


def test_outcome_counts(outcomes):
    dut = Counter(classify(r, d) for _, r, d in outcomes["dut"])
    ref = Counter(classify(r, d) for _, r, d in outcomes["ref"])
    assert dut == {"verified_correct": 417, "flagged_data_ok": 114, "flagged_data_wrong": 53}
    assert ref == {"verified_correct": 356, "flagged_data_ok": 146, "flagged_data_wrong": 82}


def test_fault_detection_and_false_alarms(outcomes):
    faulty = [r for lab, r, _ in outcomes["dut"] if "fault" in lab]
    clean = [r for lab, r, _ in outcomes["dut"] if "fault" not in lab]
    assert len(faulty) == 118 and all(r.flags.fault_detected for r in faulty)
    assert len(clean) == 466 and not any(r.flags.fault_detected for r in clean)
    assert sum(r.flags.recovered for r in faulty) == 61


def test_mean_latency(outcomes):
    lat = [r.latency for _, r, _ in outcomes["dut"]]
    assert round(sum(lat) / len(lat), 2) == 5.56
