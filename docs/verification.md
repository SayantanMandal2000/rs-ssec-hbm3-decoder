# Verification

![Verification flow](figures/fig09_verif.svg)

## Golden model

`model/rs_ssec/` is a bit-accurate Python model of both decoders, including the
syndrome-register fault-injection point. `pytest` checks it against **every**
expected value stored in the testbenches, so the model, the generators and the
RTL expectations cannot drift apart.

| Test file | What it checks |
|---|---|
| `tests/test_gf16.py` | 0x1100B is primitive; field axioms; constant-matrix form = multiplication |
| `tests/test_codec.py` | encoder output is a codeword; every single data error corrected, RS(19,17) and RS(29,27) |
| `tests/test_testbench_vectors.py` | model reproduces all 100 + 150 baseline vectors and all 584 × 2 fault-test status words and data |
| `tests/test_headline_results.py` | 417/114/53 vs 356/146/82, 118/118 detected, 0/466 false alarms, 61 recovered, mean latency 5.56 |
| `tests/test_generated_files.py` (`slow`) | generators reproduce the committed CSE banks and testbenches byte for byte |

## RTL testbenches

| Testbench | DUT | Vectors | Pass message |
|---|---|---:|---|
| `tb_rs_ssec_decoder` | paper-wise RS(19,17) | 100 | `ALL 100 TESTS PASSED` |
| `tb_rs_ssec_decoder_29_27` | paper-wise RS(29,27) | 150 | `ALL 150 TESTS PASSED` |
| `tb_rs_ssec_decoder_ft` | proposed (DUT) and paper-like (REF) side by side | 584 | `TB_RS_SSEC_DECODER_FT PASSED (584 vectors)` |
| `tb_hbm3_codeword_check` | syndrome block on known HBM3 codewords | 4 | `CODEWORDS VALID` |

The fault-injection test (`scripts/gen_ft_tb.py`, seed 2026) has 84 directed and
500 random words: 125 clean, 231 single data errors, 57 parity errors, 53 double
errors, 61 transient and 57 permanent decoder faults. DUT and REF receive the
same word and the same `inj_mask` on the same cycle; every flag, position,
latency and data word is compared with the model.

## Running

```bash
make test        # model tests (seconds)
make test-all    # + generated-file freshness
make sim         # Icarus Verilog regression, all four testbenches
make sim-xsim    # same with Vivado xsim
make project     # Vivado GUI project in build/vivado
```

## Status

| Flow | Status |
|---|---|
| Vivado xsim, all four testbenches | passed (author's runs; waveforms in `docs/waveforms/`) |
| Python model tests | 24/24 passing |
| Icarus Verilog / Verilator in CI | configured; confirm on the first CI run |
| Vivado synthesis | script ready (`make synth`), numbers not yet collected |
