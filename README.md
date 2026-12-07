# Self-Checking RS(19,17) SSEC Decoder for HBM3

[![CI](https://github.com/<your-github-username>/rs-ssec-hbm3-decoder/actions/workflows/ci.yml/badge.svg)](https://github.com/<your-github-username>/rs-ssec-hbm3-decoder/actions/workflows/ci.yml)
![Verilog-2005](https://img.shields.io/badge/HDL-Verilog--2005-blue)
![Python 3.9+](https://img.shields.io/badge/model-Python%203.9%2B-blue)
![License: MIT](https://img.shields.io/badge/license-MIT-green)

Verilog RTL, a bit-accurate Python model and a full verification setup for a
**single-symbol-error-correcting Reed–Solomon decoder** for HBM3 on-die ECC.

The repository contains two designs:

* **Paper-wise decoder**: a faithful implementation of the inverse-free decoder of
  Kwon *et al.*, *IEEE TVLSI*, vol. 34, no. 8, pp. 2666–2670, 2026.
* **Proposed decoder**: the same core with three modifications:
  * **Mod 1**: one shared XOR network for all 34 constant multipliers (1,667 → 165 XOR2).
  * **Mod 2**: a syndrome check of the corrected word against the decoder's own claim.
  * **Mod 3**: clear and re-decode, which recovers transient faults.

![Proposed decoder datapath](docs/figures/fig05_ft_arch.svg)

## Key results

Results from the 584-word fault-injection test, verified in Vivado xsim and reproduced by `make test`:

| | Paper-like reference | **Proposed** |
|---|---:|---:|
| Words delivered verified and correct | 356 | **417** |
| Injected decoder faults detected | – | **118 / 118** |
| False alarms on fault-free words | – | **0 / 466** |
| Transient faults recovered | 0 | **61 / 61** |
| Wrong data marked as verified | 0 | **0** |
| XOR2 gates (structural count, before synthesis) | 2,949 | **2,185 (−25.9 %)** |
| Latency | combinational | 4 clocks (8 on retry) |

More detail: [docs/results.md](docs/results.md) · per-word data: [results/fault_injection_584.csv](results/fault_injection_584.csv)

## Repository structure

```
rs-ssec-hbm3-decoder/
├── rtl/                               Synthesizable Verilog-2005
│   ├── gf16_func.vh                   GF(2^16) constant functions, poly 0x1100B (GF16_POLY)
│   ├── gf16_cmul.v                    one constant multiplier (paper mapping)
│   ├── gf16_cmul_bank_cse_p17.v       [generated] Mod 1 shared network, 34 products
│   ├── gf16_cmul_bank_cse_p19.v       [generated] Mod 1 shared network, 38 products
│   ├── rs_syndrome.v                  S1, S2 (Horner form)
│   ├── rs_ssec_err_vec_gen.v          location + magnitude cells (NPOS, USE_CSE)
│   ├── rs_ssec_decoder.v              TOP: paper-wise combinational decoder
│   ├── rs_ssec_decoder_ft.v           TOP: proposed decoder, FSM + Mods 1–3
│   └── rtl.f                          file list
├── tb/                                Self-checking testbenches
│   ├── tb_rs_ssec_decoder.v           paper-wise RS(19,17), 100 vectors
│   ├── tb_rs_ssec_decoder_29_27.v     [generated] paper-wise RS(29,27), 150 vectors
│   ├── tb_rs_ssec_decoder_ft.v        [generated] DUT vs REF, 584 words + fault injection
│   ├── tb_hbm3_codeword_check.v       field-polynomial / symbol-order check
│   └── data/hbm3_codewords.mem
├── model/rs_ssec/                     Bit-accurate Python reference model (pip-installable)
│   ├── gf16.py                        field arithmetic, constant matrices
│   ├── codec.py                       encoder, syndromes, packing
│   └── decoder.py                     paper-wise and self-checking decoders, fault model
├── scripts/                           Generators (deterministic, checked in CI)
│   ├── gen_cse_bank.py                Paar greedy CSE → Verilog, exhaustive self-check
│   ├── gen_ft_tb.py                   584-word fault-injection testbench
│   ├── gen_vectors.py                 baseline vectors, polynomial check
│   └── export_results.py              results/*.csv and summary.md from the model
├── tests/                             pytest: field, codec, every TB vector, headline numbers
├── sim/
│   ├── run.sh                         regression runner (Icarus Verilog or Vivado xsim)
│   ├── regress.list                   testbenches and pass patterns
│   └── vivado_project.tcl             creates a Vivado GUI project
├── syn/vivado/synth_compare.tcl       OOC synthesis: paper, +Mod 1, FT original, FT proposed
├── results/                           fault_injection_584.csv, summary.md
├── docs/
│   ├── architecture.md                code, datapath, interface, parameters
│   ├── verification.md                model, testbenches, how to run, status
│   ├── results.md                     tables, charts, waveforms
│   ├── design-notes.md                design choices and limitations
│   ├── figures/                       12 IEEE-style figures (SVG, PDF, 600-dpi PNG)
│   │   └── src/                       TikZ sources + build.sh
│   ├── waveforms/                     Vivado xsim screenshots
│   └── paper/                         IEEE-format project paper (PDF)
├── .github/                           CI workflow, PR and issue templates
├── Makefile                           make help
├── pyproject.toml                     model package + pytest config
├── CITATION.cff  CHANGELOG.md  CONTRIBUTING.md  LICENSE
└── README.md
```

## Quick start

```bash
git clone https://github.com/<your-github-username>/rs-ssec-hbm3-decoder.git
cd rs-ssec-hbm3-decoder
make install      # Python model + pytest
make test         # model vs every testbench vector, headline numbers
make sim          # RTL regression with Icarus Verilog (all four testbenches)
```

With Vivado:

```bash
make sim-xsim                      # batch regression with xsim
make project                       # GUI project in build/vivado/rs_ssec.xpr
make synth PART=xc7a100tcsg324-1   # area/timing of all four variants → syn/vivado/reports/
```

In the Vivado GUI, add `rtl/*.v` and `rtl/gf16_func.vh` as design sources and `tb/*.v` as
simulation sources. Set the top to `tb_rs_ssec_decoder_ft` and run `run all`. Expect:

```
*** TB_RS_SSEC_DECODER_FT PASSED (584 vectors) ***
```

## Using the decoder

```verilog
rs_ssec_decoder_ft #(.N(19), .K(17), .NPOS(17), .USE_CSE(1), .ENABLE_CHECK(1)) u_dec (
    .clk(clk), .rst_n(rst_n),
    .in_valid(rd_valid), .in_ready(rd_ready), .in_cw(rd_word),
    .inj_en(1'b0), .inj_persistent(1'b0), .inj_mask(32'd0),     // verification only
    .out_valid(dec_valid), .out_data(dec_data), .out_cw(), .out_L(), .out_pos(),
    .verified(dec_ok), .no_error(), .corrected(), .uncorrectable(dec_ue),
    .fault_detected(dec_fault), .recovered(), .recovery_fail(dec_fail),
    .cnt_words(), .cnt_faults(), .cnt_recovered());
```

Use `out_data` only when `verified` is high. The full port and parameter tables are in
[docs/architecture.md](docs/architecture.md).

| Status flag | Meaning |
|---|---|
| `verified` | output passed the syndrome check |
| `no_error` / `corrected` | verified, with no error / with one data symbol corrected |
| `uncorrectable` | both attempts agree the word cannot be corrected |
| `fault_detected` | an inconsistency was seen, or a retry changed the outcome |
| `recovered` | first attempt failed, second verified (transient fault) |
| `recovery_fail` | still inconsistent after the retry (permanent fault) |

## How it works

| | |
|---|---|
| ![paper](docs/figures/fig01_paper_arch.svg) | **Baseline.** 17 position cells test `S1·αⁱ ⊕ S2 = 0` and add `S1·α⁻ⁱ`. No inverse, no LUT. |
| ![cse](docs/figures/fig04_cse.svg) | **Mod 1.** All constant products are built from one shared XOR network. The generator checks it over all 65,536 inputs. |
| ![check](docs/figures/fig06_checker.svg) | **Mods 2 and 3.** `consistent = (S′ = 0) ⊕ ue`. Because the code has distance 3, any wrong correction of a word with at most one bad symbol makes S′ ≠ 0. |

## Verification

The **Python model** in `model/rs_ssec/` is the golden reference. The pytest suite checks
three things:

* The model reproduces every expected value stored in the four testbenches.
* The generators rebuild the committed RTL and testbenches byte for byte.
* The headline numbers in this README are correct.

CI runs the model tests, the Icarus Verilog regression and a Verilator lint on every push.
See [docs/verification.md](docs/verification.md).

| Check | Result |
|---|---|
| Paper-wise RS(19,17) / RS(29,27), Vivado xsim | 100/100, 150/150 |
| Proposed decoder, 584 words with fault injection, Vivado xsim | passed, bit-exact |
| Model test suite | 24/24 |

## Limitations

* Synthesis area and timing are not yet measured. The cost figures above are structural gate counts.
* With the paper's 17-way search, errors in parity symbols are flagged rather than corrected (the data is intact). `NPOS = 19` fixes this.
* Faults were injected into the syndrome register only.

More in [docs/design-notes.md](docs/design-notes.md).

## Citation

If you use this work, please cite the base paper and this repository (see [CITATION.cff](CITATION.cff)):

> J. Kwon, J. Kim, J. Yoon, H. Jeong, and I.-C. Park, "A hardware-efficient Reed–Solomon
> decoding architecture for single-symbol error correcting in high-bandwidth memory,"
> *IEEE Trans. VLSI Syst.*, vol. 34, no. 8, pp. 2666–2670, Aug. 2026.

## Author

**Riya Das**, M.E. Communication, BITS Pilani, Hyderabad Campus.
Coding Theory & Practice course project, supervised by **Prof. Runa Kumari**.

Released under the [MIT License](LICENSE).
