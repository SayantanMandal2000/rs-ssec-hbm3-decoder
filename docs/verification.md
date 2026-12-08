# Verification plan and status

![Verification flow](figures/fig09_verif.svg)

The bit-accurate Python model in `model/rs_ssec/` is the single golden reference.
Every other layer is checked against it.

```
           ┌──────────── proofs (docs/theory.md) ────────────┐
           │                                                  │
  model/rs_ssec ──pytest──► every expected value in verif/tb/*.v
       │                                  │
       ├── scripts/gen_*.py  ──► generated RTL + testbenches (byte-for-byte freshness test)
       ├── verif/cocotb      ──► scoreboard for constrained-random RTL simulation
       └── experiments/      ──► statistical fault campaigns (E1–E5)
                                          │
  verif/sva  ──bind──► rs_ssec_decoder_ft (protocol, latency, flag and codeword properties)
```

## Layers

| Layer | Location | Tool | What it establishes | Status |
|---|---|---|---|---|
| L0 Proofs | `docs/theory.md` | paper and pencil | location, detection guarantee, recovery, exact miscorrection rate | written; every statement has a mechanical check below |
| L1 Model unit tests | `tests/` | pytest | field axioms, codec, Theorems 1–2 on all single-bit upsets, fast-path equivalence, XOR budget | 65/65 passing |
| L2 Model vs RTL expectations | `tests/test_testbench_vectors.py` | pytest | model reproduces all 100 + 150 + 584×2 stored results | passing |
| L3 Directed/vector RTL tests | `verif/tb/` | Icarus, xsim | RTL = expected values, incl. latency | 4/4 passing in Vivado xsim |
| L4 Constrained-random RTL | `verif/cocotb/` | cocotb + Icarus/Verilator | cycle-level scoreboard vs model, functional coverage closure | written; runs in CI |
| L5 Assertions | `verif/sva/` | xsim (`make sim-sva`) | 19 port-level properties on every test | written; run with Vivado |
| L6 Statistical campaigns | `experiments/` | model | detection, recovery, SDC/DUE rates with 95 % CIs | done |
| L7 Formal equivalence | `flow/equiv/` | Yosys SAT | Mod 1 equals the paper's multipliers for **all** inputs (bank, cell array, decoder) | in CI (open-source flow) |
| L8 Bounded formal | `verif/formal/`, `flow/formal/` | SymbiYosys + Yices | protocol, latency, flags, counters and codeword property under any input and any fault, depth 20 | in CI (open-source flow) |
| L3b Second simulator | `sim/run.sh -t verilator` | Verilator 5 | the 4 testbenches on an independent simulator | in CI (open-source flow) |

## Testbenches (L3)

| Testbench | DUT | Vectors | Pass message |
|---|---|---:|---|
| `tb_rs_ssec_decoder` | paper-wise RS(19,17) | 100 | `ALL 100 TESTS PASSED` |
| `tb_rs_ssec_decoder_29_27` | paper-wise RS(29,27) | 150 | `ALL 150 TESTS PASSED` |
| `tb_rs_ssec_decoder_ft` | proposed (DUT) and paper-like (REF) side by side | 584 | `TB_RS_SSEC_DECODER_FT PASSED (584 vectors)` |
| `tb_hbm3_codeword_check` | syndrome block on known HBM3 codewords | 4 | `CODEWORDS VALID` |

The 584-word test (`scripts/gen_ft_tb.py`, seed 2026) has 84 directed and 500
random words: 125 clean, 231 single data errors, 57 parity errors, 53 double
errors, 61 transient and 57 permanent decoder faults.

## cocotb bench (L4)

`verif/cocotb/test_rs_ssec_decoder_ft.py`

* `test_directed_every_position`: a single error in every searched position, with and without a fault.
* `test_constrained_random`: `WORDS` words drawn from 7 weighted classes. The model predicts each one and every flag, position, L, data, latency and counter is compared. Functional coverage of class × outcome × latency and of every corrected position is checked for closure.
* `test_reset_clears_state`: asynchronous reset in the middle of a decode.

Run `make cocotb` for both configurations, or `make -C verif/cocotb SIM=verilator WORDS=20000 SEED=7`.

## Assertions (L5)

`verif/sva/rs_ssec_decoder_ft_sva.sv`, attached by `rs_ssec_sva_bind.sv`:

| Group | Properties |
|---|---|
| Protocol | `out_valid` one-cycle pulse; `in_ready` on result; one word in flight |
| Latency | exactly 4 or 8 cycles; always 4 without the check; no early result |
| Flags | {verified, uncorrectable, recovery_fail} one-hot; verified ⇒ no_error ⊕ corrected; recovered ⇒ verified ∧ fault_detected; recovery_fail ⇒ fault_detected |
| Location | `out_L` one-hot or zero, consistent with `out_pos` |
| Data | verified ⇒ `out_cw` is a codeword (independent syndrome block); uncorrectable ⇒ not a codeword |
| Counters | advance exactly with `out_valid`, `fault_detected`, `recovered` |
| X-safety | no X/Z on any output when `out_valid` |
| Cover | every outcome, retry latency, every corrected position |

## Running

```bash
make test test-all     # L1, L2
make sim               # L3, Icarus
make sim-xsim          # L3, Vivado xsim
make sim-sva           # L3 + L5, Vivado xsim
make cocotb            # L4
make experiments plots # L6
make equiv formal      # L7, L8
make sim-verilator     # L3b
make oss               # whole open-source flow (see flow/README.md)
```

## Open items

* Run L4 and L5 for the first time. Neither cocotb nor a simulator was available where they were written, so make the cocotb CI job blocking after its first green run.
* The formal proofs are bounded (depth 20). Unbounded k-induction needs invariants that tie the harness to the FSM state.
* Add RTL injection ports for the corrected-word and claim registers, so E3 can run at RTL level too.
* Run synthesis (`make synth`) to replace the structural gate counts.
