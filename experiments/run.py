#!/usr/bin/env python3
"""Run the experiments defined in experiments/configs/*.yaml.

    python3 experiments/run.py                 # all experiments
    python3 experiments/run.py E2 E4           # selected ids
    python3 experiments/run.py --quick         # 1/50 of the samples (CI smoke test)

Each experiment writes experiments/results/<ID>/summary.json (counts, rates with
95 % Wilson intervals, provenance) and table.md. Results are deterministic for a
given config and seed, independent of the number of worker processes.
"""

from __future__ import annotations

import argparse
import json
import os
import random
import re
import sys
import time
from multiprocessing import Pool
from pathlib import Path

import numpy as np
import yaml

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "model"))
sys.path.insert(0, str(ROOT / "experiments"))

from lib.provenance import provenance  # noqa: E402
from lib.stats import fmt, rate  # noqa: E402
from rs_ssec import Fault, RSCode, decode_ft, pack, unpack  # noqa: E402
from rs_ssec.fast import FastGF, miscorrection_probability  # noqa: E402

CONFIGS = ROOT / "experiments" / "configs"
RESULTS = ROOT / "experiments" / "results"
CHUNK = 2000
OUTCOMES = ("correct", "recovered", "DUE", "SDC")
OUTCOME_HELP = {
    "correct": "verified, data correct, no fault flag (fault masked or absent)",
    "recovered": "fault detected and corrected by re-decoding; data verified and correct",
    "DUE": "detected unrecoverable: output not verified (flagged to the system)",
    "SDC": "silent data corruption: output marked verified but data wrong",
}


# ----------------------------------------------------------------------------- outcome taxonomy
def classify(r, data: int) -> str:
    if r.flags.verified:
        if r.data != data:
            return "SDC"
        return "recovered" if r.flags.fault_detected else "correct"
    return "DUE"


def site_width(site: str, code: RSCode, npos: int) -> int:
    return {"syndrome": 32, "corrected": 16 * code.n, "claim": 2, "location": npos}[site]


# ----------------------------------------------------------------------------- fault campaign
def _campaign_chunk(args):
    cfg, fm_idx, chunk_idx, count = args
    fm = cfg["fault_models"][fm_idx]
    rnd = random.Random(f"{cfg['seed']}/{fm_idx}/{chunk_idx}")
    code = RSCode()
    npos = code.k
    mix = cfg["error_mix"]
    kinds, weights = list(mix), list(mix.values())
    width = site_width(fm["site"], code, npos)
    counts = {d: {o: 0 for o in OUTCOMES} for d in cfg["decoders"]}
    by_err = {d: {k: {o: 0 for o in OUTCOMES} for k in kinds} for d in cfg["decoders"]}
    for _ in range(count):
        data = [rnd.randrange(1 << 16) for _ in range(code.k)]
        rx = code.encode(data)
        kind = rnd.choices(kinds, weights)[0]
        if kind == "single_data":
            rx[rnd.randrange(code.k)] ^= rnd.randrange(1, 1 << 16)
        mask = 1 << rnd.randrange(width) if fm["mask"] == "single_bit" else rnd.randrange(1, 1 << width)
        fault = Fault(fm["site"], mask, fm["persistent"])
        for d in cfg["decoders"]:
            r = decode_ft(code, rx, check=(d == "proposed"), faults=[fault])
            o = classify(r, pack(data))
            counts[d][o] += 1
            by_err[d][kind][o] += 1
    return fm_idx, counts, by_err


def run_fault_campaign(cfg: dict, quick: bool) -> dict:
    n = max(CHUNK, cfg["words"] // (50 if quick else 1))
    jobs = []
    for fi in range(len(cfg["fault_models"])):
        left, ci = n, 0
        while left > 0:
            jobs.append((cfg, fi, ci, min(CHUNK, left)))
            left -= CHUNK
            ci += 1
    with Pool(os.cpu_count()) as pool:
        parts = pool.map(_campaign_chunk, jobs)
    res = []
    for fi, fm in enumerate(cfg["fault_models"]):
        tot = {d: {o: 0 for o in OUTCOMES} for d in cfg["decoders"]}
        for idx, counts, _ in parts:
            if idx == fi:
                for d in counts:
                    for o in OUTCOMES:
                        tot[d][o] += counts[d][o]
        entry = {"fault_model": fm, "words": n, "decoders": {}}
        for d in cfg["decoders"]:
            entry["decoders"][d] = {o: rate(tot[d][o], n) for o in OUTCOMES}
        res.append(entry)
    return {"words_per_fault_model": n, "outcomes": OUTCOME_HELP, "results": res}


def table_fault_campaign(s: dict) -> str:
    L = ["| Fault model | Decoder | correct | recovered | DUE | SDC |", "|---|---|---:|---:|---:|---:|"]
    for e in s["results"]:
        for d, r in e["decoders"].items():
            L.append(f"| {e['fault_model']['name']} | {d} | " + " | ".join(fmt(r[o]) for o in OUTCOMES) + " |")
    L += ["", f"{s['words_per_fault_model']:,} words per fault model; 95 % Wilson intervals in brackets.", ""]
    L += [f"* **{k}**: {v}" for k, v in s["outcomes"].items()]
    return "\n".join(L)


# ----------------------------------------------------------------------------- multi-symbol errors
def run_multi_error(cfg: dict, quick: bool) -> dict:
    samples = cfg["samples"] // (50 if quick else 1)
    fg = FastGF()
    rng = np.random.default_rng(cfg["seed"])
    out = []
    for c in cfg["codes"]:
        n, k, npos = c["n"], c["k"], c["npos"]
        for w in cfg["weights"]:
            hits, done = 0, 0
            while done < samples:
                m = min(1_000_000, samples - done)
                pos = np.argsort(rng.random((m, n)), axis=1)[:, :w]
                val = rng.integers(1, 1 << 16, size=(m, w))
                s1, s2 = fg.syndromes_of_errors(pos, val)
                hits += int((fg.locate(s1, s2, npos) >= 0).sum())
                done += m
            theory = miscorrection_probability(n, npos) if w == 2 else npos / 65537
            out.append(
                {
                    "code": f"RS({n},{k})",
                    "npos": npos,
                    "weight": w,
                    "miscorrection": rate(hits, samples),
                    "theory": theory,
                    "theory_kind": "exact" if w == 2 else "uniform-syndrome approximation npos/(2^16+1)",
                }
            )
    # bit-level cross-check of the fast path on RS(19,17)
    rnd, code, agree, nval = random.Random(cfg["seed"]), RSCode(), 0, cfg["validate_full_model"]
    for _ in range(nval):
        w = rnd.choice(cfg["weights"])
        data = [rnd.randrange(1 << 16) for _ in range(17)]
        rx = code.encode(data)
        ps = rnd.sample(range(19), w)
        vs = [rnd.randrange(1, 1 << 16) for _ in ps]
        for p, v in zip(ps, vs):
            rx[p] ^= v
        s1, s2 = fg.syndromes_of_errors(np.array([ps]), np.array([vs]))
        located = fg.locate(s1, s2, 17)[0] >= 0
        r = decode_ft(code, rx)
        full = "SDC" if (r.flags.verified and r.data != pack(data)) else "DUE"
        agree += full == ("SDC" if located else "DUE")
    return {"samples": samples, "results": out, "full_model_crosscheck": {"words": nval, "agree": agree}}


def table_multi_error(s: dict) -> str:
    L = ["| Code | NPOS | Error weight | Miscorrection (measured) | Theory | Ratio |", "|---|---:|---:|---:|---:|---:|"]
    for e in s["results"]:
        r = e["miscorrection"]
        L.append(
            f"| {e['code']} | {e['npos']} | {e['weight']} | {fmt(r, pct=False)} | {e['theory']:.3e} | "
            f"{r['p'] / e['theory']:.3f} |"
        )
    x = s["full_model_crosscheck"]
    L += [
        "",
        f"{s['samples']:,} random error patterns per row. Every other pattern is flagged uncorrectable by the "
        "proposed decoder (DUE); the paper-wise RTL has no uncorrectable output, so all of them leave it silently wrong.",
        f"Fast path vs bit-level model: {x['agree']}/{x['words']} agree.",
    ]
    return "\n".join(L)


# ----------------------------------------------------------------------------- NPOS trade-off
def _bank_cost(npos: int):
    txt = (ROOT / "rtl" / f"gf16_cmul_bank_cse_p{npos}.v").read_text()
    m = re.search(r"independent multipliers (\d+), shared CSE network (\d+)", txt)
    d = re.search(r"independent (\d+), shared (\d+)", txt.split("logic depth", 1)[1])
    return int(m.group(1)), int(m.group(2)), int(d.group(2))


def run_npos_tradeoff(cfg: dict, quick: bool) -> dict:
    n = max(500, cfg["words"] // (50 if quick else 1))
    code, out = RSCode(), []
    for npos in cfg["npos"]:
        rnd = random.Random(f"{cfg['seed']}/{npos}")
        corrected = verified = 0
        for _ in range(n):
            data = [rnd.randrange(1 << 16) for _ in range(17)]
            rx = code.encode(data)
            rx[rnd.choice((17, 18))] ^= rnd.randrange(1, 1 << 16)
            r = decode_ft(code, rx, npos=npos)
            verified += r.flags.verified and r.data == pack(data)
            corrected += r.flags.corrected
        indep, shared, depth = _bank_cost(npos)
        out.append(
            {
                "npos": npos,
                "parity_errors_corrected": rate(corrected, n),
                "parity_errors_verified_correct": rate(verified, n),
                "constant_products": 2 * npos,
                "xor2_independent": indep,
                "xor2_shared": shared,
                "depth_shared": depth,
            }
        )
    return {"words": n, "results": out}


def table_npos(s: dict) -> str:
    L = [
        "| NPOS | Parity errors corrected | Constant products | XOR2 (independent) | XOR2 (shared) | Depth |",
        "|---:|---:|---:|---:|---:|---:|",
    ]
    for e in s["results"]:
        L.append(
            f"| {e['npos']} | {fmt(e['parity_errors_corrected'])} | {e['constant_products']} | "
            f"{e['xor2_independent']:,} | {e['xor2_shared']} | {e['depth_shared']} |"
        )
    L.append(f"\n{s['words']:,} words with one parity-symbol error per NPOS value.")
    return "\n".join(L)


# ----------------------------------------------------------------------------- TB reproduction
def run_tb_reproduction(cfg: dict, quick: bool) -> dict:
    sys.path.insert(0, str(ROOT / "scripts"))
    from export_results import read_tb, word_class

    m, labels = read_tb(ROOT / cfg["testbench"])
    code = RSCode()
    tot = {d: {o: 0 for o in OUTCOMES} for d in ("proposed", "reference")}
    for i, rx in m["rx"].items():
        inj = m["inj"][i]
        for d in tot:
            r = decode_ft(
                code,
                unpack(rx, 19),
                check=(d == "proposed"),
                inj_en=bool(inj >> 33 & 1),
                inj_persistent=bool(inj >> 32 & 1),
                inj_mask=inj & 0xFFFFFFFF,
            )
            tot[d][classify(r, m["dat"][i])] += 1
    n = len(m["rx"])
    return {
        "words": n,
        "results": {d: {o: rate(v, n) for o, v in c.items()} for d, c in tot.items()},
        "classes": dict(
            sorted({c: sum(word_class(l) == c for l in labels.values()) for c in set(map(word_class, labels.values()))}.items())
        ),
    }


def table_tb(s: dict) -> str:
    L = ["| Decoder | correct | recovered | DUE | SDC |", "|---|---:|---:|---:|---:|"]
    for d, r in s["results"].items():
        L.append(f"| {d} | " + " | ".join(f"{r[o]['k']}" for o in OUTCOMES) + " |")
    L.append(f"\n{s['words']} words: " + ", ".join(f"{k} {v}" for k, v in s["classes"].items()))
    return "\n".join(L)


KINDS = {
    "fault_campaign": (run_fault_campaign, table_fault_campaign),
    "multi_error": (run_multi_error, table_multi_error),
    "npos_tradeoff": (run_npos_tradeoff, table_npos),
    "tb_reproduction": (run_tb_reproduction, table_tb),
}


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("ids", nargs="*", help="experiment ids (default: all)")
    ap.add_argument("--quick", action="store_true", help="1/50 of the samples, for smoke tests")
    a = ap.parse_args()
    for path in sorted(CONFIGS.glob("*.yaml")):
        cfg = yaml.safe_load(path.read_text())
        if a.ids and cfg["id"] not in a.ids:
            continue
        run, table = KINDS[cfg["kind"]]
        t0 = time.time()
        summary = run(cfg, a.quick)
        summary.update(
            {
                "id": cfg["id"],
                "title": cfg["title"],
                "quick": a.quick,
                "config": cfg,
                "runtime_s": round(time.time() - t0, 1),
                "provenance": provenance(cfg),
            }
        )
        outdir = RESULTS / (cfg["id"] + ("_quick" if a.quick else ""))
        outdir.mkdir(parents=True, exist_ok=True)
        (outdir / "summary.json").write_text(json.dumps(summary, indent=2) + "\n")
        md = f"# {cfg['id']}: {cfg['title']}\n\n{table(summary)}\n"
        (outdir / "table.md").write_text(md)
        print(md)
        print(f"[{cfg['id']}] {summary['runtime_s']} s -> {outdir.relative_to(ROOT)}\n")


if __name__ == "__main__":
    main()
