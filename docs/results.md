# Results

All numbers below are reproduced by `make test` and `make results`.
Full per-word data: [`results/fault_injection_584.csv`](../results/fault_injection_584.csv),
summary: [`results/summary.md`](../results/summary.md).

## Fault injection (584 words)

| Outcome | REF (paper-like) | Proposed |
|---|---:|---:|
| Verified, data correct | 356 | **417** |
| Flagged, data correct | 146 | 114 |
| Flagged, data wrong | 82 | 53 |
| Verified, data wrong (silent) | 0 | 0 |

| Metric | Proposed |
|---|---:|
| Faults detected | 118 / 118 |
| False alarms | 0 / 466 |
| Transient faults recovered | 61 / 61 |
| Recoverable words delivered verified | 100 % (REF 85.4 %) |
| Mean latency (this fault-heavy test) | 5.56 clocks |

![Results](figures/fig10_results.svg)

The remaining flagged words are expected: 53 double errors (beyond any d = 3
decoder), 57 permanent faults (still present on the retry) and 57 parity-symbol
errors (not searched with `NPOS = 17`; data untouched).

Golden-vector run of the paper-wise RTL (1,094 words): 399 wrong words left the
decoder with no flag; the proposed decoder flags 399 of 400 erroneous outcomes.
The last one is a double error that is indistinguishable from a single error.

## Statistical fault campaigns (experiments E2–E5)

Reproduce with `make experiments plots`. The tables are in `experiments/results/*/table.md`.

**E2: faults at the RTL injection point** (50,000 words per row, 30 % clean / 70 % single-symbol error):

| Fault model | Decoder | recovered | DUE | SDC |
|---|---|---:|---:|---:|
| SEU, 1 bit, transient | reference | 0 % | 99.98 % | 0.02 % |
| | **proposed** | **100 %** | 0 % | **0 %** (≤ 0.008 %) |
| random mask, transient | reference | 0 % | 99.98 % | 0.02 % |
| | **proposed** | **100 %** | 0 % | **0 %** |
| random mask, permanent | reference | 0 % | 99.99 % | 0.01 % |
| | **proposed** | 0 % | 100 % | **0 %** |

![E2](figures/experiments/e2_syndrome_campaign.svg)

**E3: single-bit upsets in each state register** (20,000 words per row). The
reference silently corrupts 89 % of words when the corrected-word register is hit;
the proposed decoder detects every such upset and recovers every transient one.
Upsets in the location register never affect data but are not detected (see
[theory](theory.md#2-the-consistency-check-mod-2)).

![E3](figures/experiments/e3_fault_sites.svg)

**E4: undetectable miscorrection of multi-symbol errors** (10⁷ patterns per point):
measured rates match the exact formula of Theorem 4 within the 95 % intervals.

![E4](figures/experiments/e4_miscorrection.svg)

**E5: 17-way vs 19-way search.** Parity-symbol errors are corrected 0 % vs 100 % of
the time, for 165 vs 189 XOR2 in the shared network.

![E5](figures/experiments/e5_npos_tradeoff.svg)

## Structural cost (before synthesis)

Reproduce with `python3 scripts/xor_budget.py`.

| Block (XOR2) | Paper-wise | Proposed |
|---|---:|---:|
| syndrome (Horner) | 738 | 738 |
| constant products | 1,667 | 165 |
| location compare | 272 | 272 |
| correction | 272 | 272 |
| checker syndrome (Mod 2) | 0 | 738 |
| **total** | **2,949** | **2,185 (−25.9 %)** |

| Metric | Paper-wise | Proposed |
|---|---:|---:|
| Logic depth | 19 (one combinational path) | ≤ 17 per stage |
| Latency | combinational | 4 clocks, 8 on retry |
| Flip-flops | 0 | 1,366 as written (~680 lean) |
| Self-check | no | yes |

![XOR budget](figures/fig11_xor_budget.svg)

![CSE scaling](figures/fig12_cse_scaling.svg)

Synthesis area and timing are not reported yet; run `make synth PART=<part>`
(results in `syn/vivado/reports/summary.csv`).

## Waveforms (Vivado xsim)

Paper-wise RS(19,17):
![paper-wise](waveforms/paper_wise_rs19_17.png)

Paper-wise RS(29,27):
![paper-wise 29](waveforms/paper_wise_rs29_27.png)

Proposed decoder — control and status / outputs and counters:
![proposed a](waveforms/proposed_control_status.png)
![proposed b](waveforms/proposed_outputs_counters.png)
