# IP datasheet: `rs_ssec_decoder_ft` v1.0

Self-checking single-symbol-error-correcting Reed–Solomon decoder for HBM3 read data.

## Features

* RS(19,17) over GF(2¹⁶), p(x) = `0x1100B`. Parameterised N/K: RS(29,27) is verified for the core.
* Corrects any single 16-bit symbol error in the searched positions (17 data symbols by default, 19 with `NPOS = 19`).
* Flags multi-symbol errors as uncorrectable. Residual undetectable miscorrection of a random double error is 2.32 × 10⁻⁴ ([theory](theory.md)).
* Built-in output check: every verified word is guaranteed to be a codeword. A fault in the decoder's registers is detected and never reported as good data (Theorems 1–2).
* Automatic single retry recovers transient faults with no host involvement.
* Seven status flags and three 32-bit event counters.
* No inverse, no lookup tables, no memories. Verilog-2005, one clock, asynchronous active-low reset.

## Block diagram

![datapath](figures/fig05_ft_arch.svg)

## Interface

| Signal | Dir | Width | Description |
|---|---|---:|---|
| `clk` | in | 1 | clock, rising edge |
| `rst_n` | in | 1 | asynchronous reset, active low; clears all state and counters |
| `in_valid` | in | 1 | `in_cw` holds a word to decode |
| `in_ready` | out | 1 | decoder idle; a word is accepted on a rising edge with `in_valid && in_ready` |
| `in_cw` | in | 16·N | received codeword, symbol *i* = `in_cw[16i +: 16]`, data = symbols 0…K−1 |
| `inj_en` | in | 1 | **verification only**: inject `inj_mask` into {S1,S2}; tie to 0 |
| `inj_persistent` | in | 1 | **verification only**: 0 = first attempt only, 1 = every attempt |
| `inj_mask` | in | 32 | **verification only**: S1 in [31:16], S2 in [15:0] |
| `out_valid` | out | 1 | one-cycle pulse; all `out_*` and flags are valid |
| `out_data` | out | 16·K | corrected data, **use only when `verified`** |
| `out_cw` | out | 16·N | corrected codeword |
| `out_L` | out | NPOS | one-hot error location (0 = none) |
| `out_pos` | out | 5 | error position, 31 = none |
| `verified` | out | 1 | output passed the syndrome check |
| `no_error` / `corrected` | out | 1 | verified with no error / with one symbol corrected |
| `uncorrectable` | out | 1 | both attempts agree the word cannot be corrected (≥ 2 symbol errors, or a parity error with NPOS = K) |
| `fault_detected` | out | 1 | an internal inconsistency was seen on either attempt |
| `recovered` | out | 1 | first attempt failed, retry verified (transient fault) |
| `recovery_fail` | out | 1 | still inconsistent after the retry (permanent fault); data not usable |
| `cnt_words` / `cnt_faults` / `cnt_recovered` | out | 32 each | wrap-around event counters |

Exactly one of `verified`, `uncorrectable`, `recovery_fail` is high with each `out_valid`.

## Parameters

| Name | Default | Range | Effect |
|---|---|---|---|
| `N` | 19 | K+2 | code length in symbols |
| `K` | 17 | ≤ 29 tested | data symbols |
| `NPOS` | K | K or N | positions searched |
| `USE_CSE` | 1 | 0/1 | shared constant-multiplier network (falls back to 0 if no generated bank matches) |
| `ENABLE_CHECK` | 1 | 0/1 | output check and retry; 0 gives a paper-like core with the same latency |

## Timing

![timing](figures/fig08_timing.svg)

| Quantity | Value |
|---|---|
| Latency, accept edge to `out_valid` | 4 cycles; 8 cycles when a retry is taken |
| Throughput | one word per 4 cycles (a new word is accepted on the cycle after `out_valid`); 8 with a retry |
| Retry taken when | the check fails, or the first attempt claims uncorrectable |
| Words in flight | 1 (`in_ready` low while busy) |
| Pipeline stages | SYN (syndrome), COR (correction), CHK (check), CLR (clear, retry only) |

These timing properties are asserted in `verif/sva/rs_ssec_decoder_ft_sva.sv` (P1–P3).

## Resources

| | Paper-wise | This IP |
|---|---:|---:|
| XOR2 (structural, pre-synthesis) | 2,949 | 2,185 |
| Flip-flops | 0 (combinational) | 1,366 as written |
| Longest combinational stage (XOR2 levels) | 19 | ≤ 17 |
| FPGA LUT/FF, Fmax | *run `make synth PART=…`* | *pending* |

## Integration checklist

- [ ] Tie `inj_en = 0`, `inj_persistent = 0`, `inj_mask = 0`. Synthesis removes the XOR.
- [ ] Consume `out_data` only when `out_valid && verified`.
- [ ] On `uncorrectable`, report an uncorrectable read (for example poison the line or retry the access).
- [ ] On `recovery_fail`, treat it as a hard fault in the decoder and escalate.
- [ ] Read the counters for health monitoring. A rising `cnt_faults` with `cnt_recovered` keeping pace points to transient upsets.
- [ ] Hold `in_cw` stable only for the accepting cycle; the decoder buffers it internally.
- [ ] Constrain `clk`. There are no multicycle or false paths and no clock-domain crossings.

## Verification summary

| Level | Method | Status |
|---|---|---|
| Algorithm | Python reference model, 64 pytest tests, proofs in [theory.md](theory.md) | passing |
| RTL, vectors | 100 + 150 baseline, 584 fault-injection words, polynomial check | passing in Vivado xsim |
| RTL, random | cocotb constrained-random bench with model scoreboard and coverage | ready, runs in CI |
| RTL, properties | 19 SVA assertions and 23 cover points, bound with `make sim-sva` | ready (xsim) |
| Statistics | fault campaigns E2–E5, > 3 × 10⁵ faulty words, 9 × 10⁷ error patterns | done, [results](results.md) |

## Known limitations

* `out_L`, `out_pos` and the `no_error`/`corrected` distinction are not covered by the check. A flip there can mis-report them but never the data (E3).
* With NPOS = K, a parity-symbol error is reported `uncorrectable` although the data is intact.
* About 2.3 × 10⁻⁴ of random double errors are miscorrected undetectably. This is inherent to d = 3.
