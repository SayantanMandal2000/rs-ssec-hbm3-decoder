# Artifact evaluation guide

This file maps every claim in the paper and README to the command that reproduces
it, with its expected output and run time. Model-side claims need Python 3.10+
only (`make install`, or the Docker image). RTL claims need Icarus Verilog
(open source) or Vivado xsim. C11–C14 need the OSS CAD Suite (included in the Docker image).

## Setup (≈ 1 min)

```bash
git clone <repo-url> && cd rs-ssec-hbm3-decoder
python3 -m pip install -e ".[dev]"        # or: make docker && docker run --rm -v "$PWD":/work -w /work rs-ssec-dev bash
make reproduce                            # C2–C8 in one go (~2 min on 2 cores)
```

## Claims

| # | Claim | Command | Expected | Time |
|---|---|---|---|---|
| C1 | The paper-wise RTL corrects every single data-symbol error, RS(19,17) and RS(29,27) | `make sim` (or `make sim-xsim`) | `ALL 100 TESTS PASSED`, `ALL 150 TESTS PASSED` | < 1 min |
| C2 | Mod 1: 34 constant products need 165 XOR2 instead of 1,667 (−90.1 %), exhaustively verified | `python3 scripts/gen_cse_bank.py --npos 17 --out /tmp/b.v` | `XOR2 1667 -> 165 (90.1% fewer), depth 4 -> 5; verified exhaustively` | 10 s |
| C3 | Whole datapath: 2,949 → 2,185 XOR2 (−25.9 %, structural) | `python3 scripts/xor_budget.py` | totals 2,949 / 2,185 | 1 s |
| C4 | On the 584-word RTL test the proposed decoder delivers 417 verified-correct words vs 356; detects 118/118 faults, 0/466 false alarms, recovers 61/61 | `make results` and `make sim` | `results/summary.md` tables; `TB_RS_SSEC_DECODER_FT PASSED (584 vectors)` | 5 s / 1 min |
| C5 | No decoder fault on a word with ≤ 1 symbol error is ever delivered as verified wrong data (Theorems 1–2) | `python3 -m pytest tests/test_fault_model.py` and `python3 experiments/run.py E2 E3` | tests pass; SDC = 0 in every proposed row (310,000 faulty words) | 30 s |
| C6 | Every transient fault is recovered by one retry (Prop. 3) | `python3 experiments/run.py E2` | proposed, transient rows: recovered 100.00 % | 15 s |
| C7 | Undetectable miscorrection of a random double error is 2.321 × 10⁻⁴ (NPOS 17), 2.594 × 10⁻⁴ (NPOS 19), 3.836 × 10⁻⁴ (RS(29,27)) | `python3 experiments/run.py E4` | measured/theory ratios 0.97–1.03; fast path 3000/3000 agrees with the bit-level model | 50 s |
| C8 | 19-way search corrects all parity errors for +24 XOR2 | `python3 experiments/run.py E5` | 0 % vs 100 % corrected; 165 vs 189 XOR2 | 5 s |
| C9 | The cocotb bench, scoreboarded against the model, passes with full coverage closure | `make cocotb` | `PASS=3` per configuration | 2–5 min |
| C10 | The SVA properties hold on all testbenches | `make sim-sva` (Vivado) | 4/4 passed, no assertion failures | 2 min |
| C11 | Mod 1 is functionally identical to the paper's multipliers for **every** input (bank, cell array, whole decoder) | `make equiv` (Yosys) | 5 × `proven equivalent` | minutes |
| C12 | Protocol, latency, flag and counter properties hold for any input and any injected fault; every verified output is a codeword | `make formal` (SymbiYosys) | 5 tasks PASS (bounded, depth 20 / 12) | minutes |
| C13 | Same results on a second, independent simulator | `make sim-verilator` | 4/4 testbenches passed | 2 min |
| C14 | Open-source synthesis cost of the four variants | `make synth-yosys` (+ `make sky130`) | `build/synth/yosys/summary.md` | 2 min |

## Consistency checks built into the artifact

* `pytest` checks the model against **every** expected value stored in the RTL testbenches. Model and RTL expectations therefore cannot drift.
* `tests/test_generated_files.py` regenerates the CSE netlists and testbenches and compares them byte for byte.
* CI re-runs `scripts/export_results.py` and fails if `results/` changes.
* Each experiment stores its config hash, git commit and library versions in `summary.json`.

## Not reproducible from this artifact

* Silicon area and timing. Kwon et al. report 28 nm numbers; this repository reports structural gate counts only. Run `make synth PART=<part>` for FPGA numbers (Vivado required).
* The waveform screenshots in `docs/waveforms/` were captured from the author's Vivado xsim runs.
