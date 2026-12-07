# Architecture

## 1. Code and field

| Item | Value |
|---|---|
| Code | RS(19,17), single-symbol error correcting (SSEC), d = 3 |
| Symbol | 16 bits; symbol *i* = bits `[16i+15:16i]` |
| Data / parity | symbols 0–16 (272 bits) / symbols 17–18 |
| Field | GF(2^16), p(x) = x^16 + x^12 + x^3 + x + 1 = `0x1100B` (primitive), α = x |
| Generator roots | α, α² → syndromes S1 = r(α), S2 = r(α²) |

A single error of value *e* at position *i* gives S1 = e·αⁱ and S2 = e·α²ⁱ, so

```
S1·αⁱ ⊕ S2 = 0          (location test, no division)
e = S1·α⁻ⁱ              (magnitude)
```

## 2. Paper-wise decoder — `rtl/rs_ssec_decoder.v`

![Paper-wise decoder](figures/fig01_paper_arch.svg)

* `rs_syndrome` — Horner form (`HORNER=1`): two chains of ×α and ×α² constant multipliers, 738 XOR2.
* `rs_ssec_err_vec_gen` — 17 position cells. Cell *i* computes `l_i = NOR16(S1·αⁱ ⊕ S2)` and gates `S1·α⁻ⁱ` onto the correction bus.
* Correction — the gated magnitudes are XORed into the 272 data bits.
* Fully combinational; 34 constant multipliers (`gf16_cmul`), no inverse, no LUT.

![Position cell](figures/fig02_cell.svg)

## 3. Proposed decoder — `rtl/rs_ssec_decoder_ft.v`

![Proposed datapath](figures/fig05_ft_arch.svg)

Three-stage FSM (`SYN → COR → CHK`, plus `CLR` for a retry) around the same core.

### Mod 1 — shared constant-multiplier network (`USE_CSE=1`)

Each product S1·c is a 16×16 binary matrix. All 34 matrices are stacked (544 output bits) and reduced by Paar's greedy common-subexpression elimination in `scripts/gen_cse_bank.py`, which writes `rtl/gf16_cmul_bank_cse_p17.v` and checks it against GF multiplication for all 65,536 inputs.

| Products | Independent XOR2 | Shared XOR2 | Saving | Depth |
|---|---:|---:|---:|---|
| 34 (RS(19,17), NPOS = 17) | 1,667 | 165 | 90.1 % | 4 → 5 |
| 38 (RS(19,17), NPOS = 19) | 2,131 | 189 | 91.1 % | 4 → 6 |
| 54 (RS(29,27)) | 4,113 | 290 | 92.9 % | 5 |

![CSE](figures/fig04_cse.svg)

### Mod 2 — consistency check on the corrected word

The syndrome S′ of the corrected codeword is recomputed and compared with the decoder's own claim:

```
consistent = (S′ == 0) XOR ue
```

| Claim | Expected S′ |
|---|---|
| no error / corrected | 0 (output must be a codeword) |
| uncorrectable (word passed through) | ≠ 0 |

Detection guarantee: with at most one bad symbol in the received word, a wrong correction leaves the output at most two symbols away from the true codeword; no two codewords of a d = 3 code are that close, so S′ ≠ 0 and the fault is caught.

![Decision logic](figures/fig06_checker.svg)

### Mod 3 — clear and re-decode

On an inconsistent result, or an uncorrectable claim on the first attempt, the FSM enters `CLR`, clears S, ĉ, L and the claim registers, and decodes the buffered word once more (`attempt` bit limits it to one retry).

![FSM](figures/fig07_fsm.svg)

![Timing](figures/fig08_timing.svg)

### Interface

| Port | Dir | Width | Description |
|---|---|---:|---|
| `clk`, `rst_n` | in | 1 | clock, asynchronous active-low reset |
| `in_valid` / `in_ready` | in / out | 1 | input handshake (one word in flight) |
| `in_cw` | in | 304 | received codeword |
| `inj_en`, `inj_persistent`, `inj_mask` | in | 1, 1, 32 | verification-only fault injection into {S1,S2}; tie `inj_en = 0` in a product |
| `out_valid` | out | 1 | result valid (4 clocks after accept, 8 on retry) |
| `out_data` / `out_cw` | out | 272 / 304 | corrected data / codeword — use only when `verified` |
| `out_L` / `out_pos` | out | NPOS / 5 | one-hot location / position (31 = none) |
| `verified`, `no_error`, `corrected`, `uncorrectable`, `fault_detected`, `recovered`, `recovery_fail` | out | 1 each | status flags |
| `cnt_words`, `cnt_faults`, `cnt_recovered` | out | 32 each | running counters |

### Parameters

| Parameter | Default | Meaning |
|---|---|---|
| `N`, `K` | 19, 17 | code length / data symbols |
| `NPOS` | `K` | positions searched; 19 also corrects parity-symbol errors (+24 XOR2 with CSE) |
| `USE_CSE` | 1 | Mod 1 on/off (falls back to independent multipliers if no generated bank fits) |
| `ENABLE_CHECK` | 1 | Mods 2 and 3 on/off (0 = paper-like reference used in the testbench) |
