"""cocotb testbench for rs_ssec_decoder_ft.

Every result is compared with the bit-accurate Python model (model/rs_ssec):
all seven flags, position, location vector, data and codeword, latency and the
three counters. Functional coverage of word class x outcome x latency and of
every corrected position is collected and checked at the end.

Latency convention: the model's 4 / 8 clocks count the accepting cycle; in
cocotb the result is visible after the 3rd / 7th rising edge following it.
"""

from __future__ import annotations

import os
import random
from collections import Counter

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, ReadOnly, RisingEdge

from rs_ssec import Fault, RSCode, decode_ft, pack, unpack

CHECK = int(os.environ.get("ENABLE_CHECK", "1")) != 0
NPOS = int(os.environ.get("NPOS", "17"))
WORDS = int(os.environ.get("WORDS", "3000"))
SEED = int(os.environ.get("SEED", "2026"))
FLAGS = ("verified", "no_error", "corrected", "uncorrectable", "fault_detected", "recovered", "recovery_fail")
CODE = RSCode()


# ----------------------------------------------------------------------------- stimulus
CLASSES = {  # name: weight
    "clean": 15,
    "single_data": 40,
    "single_parity": 8,
    "double": 7,
    "transient_fault": 15,
    "transient_fault+error": 7,
    "permanent_fault": 8,
}


def make_word(rnd: random.Random, cls: str):
    data = [rnd.randrange(1 << 16) for _ in range(CODE.k)]
    rx = CODE.encode(data)
    if cls in ("single_data", "transient_fault+error"):
        rx[rnd.randrange(CODE.k)] ^= rnd.randrange(1, 1 << 16)
    elif cls == "single_parity":
        rx[rnd.choice((17, 18))] ^= rnd.randrange(1, 1 << 16)
    elif cls == "double":
        for p in rnd.sample(range(CODE.n), 2):
            rx[p] ^= rnd.randrange(1, 1 << 16)
    inj = None
    if "fault" in cls:
        # half single-bit (SEU-like), half random multi-bit
        mask = 1 << rnd.randrange(32) if rnd.random() < 0.5 else rnd.randrange(1, 1 << 32)
        inj = (mask, cls == "permanent_fault")
    return rx, pack(data), inj


# ----------------------------------------------------------------------------- driver / checker
async def reset(dut):
    dut.rst_n.value = 0
    dut.in_valid.value = 0
    dut.in_cw.value = 0
    dut.inj_en.value = 0
    dut.inj_persistent.value = 0
    dut.inj_mask.value = 0
    for _ in range(3):
        await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await FallingEdge(dut.clk)


async def decode_one(dut, rx, inj):
    """Drive one word, wait for the result, return (outputs dict, cycles)."""
    while int(dut.in_ready.value) != 1:
        await FallingEdge(dut.clk)
    dut.in_cw.value = pack(rx)
    dut.in_valid.value = 1
    dut.inj_en.value = int(inj is not None)
    dut.inj_persistent.value = int(bool(inj and inj[1]))
    dut.inj_mask.value = inj[0] if inj else 0
    await RisingEdge(dut.clk)  # accepting edge
    await FallingEdge(dut.clk)
    dut.in_valid.value = 0
    cycles = 0
    while True:
        await RisingEdge(dut.clk)
        await ReadOnly()
        cycles += 1
        assert cycles <= 8, "no out_valid within 8 cycles"
        if int(dut.out_valid.value) == 1:
            break
        assert int(dut.in_ready.value) == 0, "in_ready high while busy"
    out = {f: int(getattr(dut, f).value) for f in FLAGS}
    out.update(
        pos=int(dut.out_pos.value),
        L=int(dut.out_L.value),
        data=int(dut.out_data.value),
        cw=int(dut.out_cw.value),
        words=int(dut.cnt_words.value),
        faults=int(dut.cnt_faults.value),
        rec=int(dut.cnt_recovered.value),
    )
    await FallingEdge(dut.clk)
    dut.inj_en.value = 0
    return out, cycles


def expected(rx, inj):
    faults = [Fault("syndrome", inj[0], inj[1])] if inj else []
    return decode_ft(CODE, rx, check=CHECK, npos=NPOS, faults=faults)


def outcome(r, data):
    if r.flags.verified:
        return "SDC" if r.data != data else ("recovered" if r.flags.fault_detected else "correct")
    return "DUE"


class Scoreboard:
    def __init__(self):
        self.words = self.faults = self.rec = 0
        self.cov = Counter()
        self.pos = Counter()

    def check(self, dut, cls, rx, data, inj, got, cycles):
        exp = expected(rx, inj)
        for f in FLAGS:
            assert got[f] == int(getattr(exp.flags, f)), f"{cls}: {f} = {got[f]}, model {getattr(exp.flags, f)}"
        assert got["pos"] == exp.position, f"{cls}: pos {got['pos']} vs {exp.position}"
        assert got["L"] == exp.location, f"{cls}: L {got['L']:x} vs {exp.location:x}"
        assert got["data"] == exp.data, f"{cls}: data mismatch"
        assert unpack(got["cw"], CODE.n)[: CODE.k] == unpack(exp.data, CODE.k), f"{cls}: out_cw/out_data mismatch"
        assert cycles == exp.latency - 1, f"{cls}: latency {cycles + 1} vs {exp.latency}"
        self.words += 1
        self.faults += exp.flags.fault_detected
        self.rec += exp.flags.recovered
        assert (got["words"], got["faults"], got["rec"]) == (self.words, self.faults, self.rec), "counter mismatch"
        self.cov[(cls, outcome(exp, data), exp.latency)] += 1
        if exp.flags.corrected:
            self.pos[exp.position] += 1

    def report(self, log):
        log.info("functional coverage: class x outcome x latency")
        for k in sorted(self.cov):
            log.info("  %-24s %-10s %d clk : %6d", *k, self.cov[k])
        log.info("corrected positions hit: %s", dict(sorted(self.pos.items())))


# ----------------------------------------------------------------------------- tests
@cocotb.test()
async def test_directed_every_position(dut):
    """Single error in every searched position, with and without a transient fault."""
    cocotb.start_soon(Clock(dut.clk, 10, "ns").start())
    await reset(dut)
    sb, rnd = Scoreboard(), random.Random(SEED)
    for p in range(NPOS):
        for inj in (None, (1 << rnd.randrange(32), False)):
            data = [rnd.randrange(1 << 16) for _ in range(CODE.k)]
            rx = CODE.encode(data)
            rx[p] ^= rnd.randrange(1, 1 << 16)
            got, cyc = await decode_one(dut, rx, inj)
            sb.check(dut, "directed", rx, pack(data), inj, got, cyc)
    assert len(sb.pos) == NPOS


@cocotb.test()
async def test_constrained_random(dut):
    """WORDS random words over all classes; coverage closure checked at the end."""
    cocotb.start_soon(Clock(dut.clk, 10, "ns").start())
    await reset(dut)
    sb, rnd = Scoreboard(), random.Random(SEED + 1)
    names, weights = list(CLASSES), list(CLASSES.values())
    for _ in range(WORDS):
        cls = rnd.choices(names, weights)[0]
        rx, data, inj = make_word(rnd, cls)
        got, cyc = await decode_one(dut, rx, inj)
        sb.check(dut, cls, rx, data, inj, got, cyc)
    sb.report(dut._log)
    outcomes = {o for (_, o, _) in sb.cov}
    assert not any(o == "SDC" and "fault" in c for (c, o, _) in sb.cov) or not CHECK, "fault caused silent corruption"
    if CHECK:
        assert {"correct", "recovered", "DUE"} <= outcomes, f"coverage hole: outcomes {outcomes}"
        assert {4, 8} <= {lat for (_, _, lat) in sb.cov}, "coverage hole: both latencies"
        assert len(sb.pos) == NPOS, f"coverage hole: corrected positions {sorted(sb.pos)}"


@cocotb.test()
async def test_reset_clears_state(dut):
    """Reset in the middle of a decode returns to IDLE with cleared outputs and counters."""
    cocotb.start_soon(Clock(dut.clk, 10, "ns").start())
    await reset(dut)
    rnd = random.Random(SEED + 2)
    rx, _, _ = make_word(rnd, "single_data")
    await decode_one(dut, rx, None)
    dut.in_cw.value = pack(rx)
    dut.in_valid.value = 1
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    dut.rst_n.value = 0
    await RisingEdge(dut.clk)
    await ReadOnly()
    assert int(dut.out_valid.value) == 0 and int(dut.in_ready.value) == 1
    assert int(dut.cnt_words.value) == 0 and int(dut.verified.value) == 0
