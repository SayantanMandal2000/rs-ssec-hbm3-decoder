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

## Structural cost (before synthesis)

| Metric | Paper-wise | Proposed |
|---|---:|---:|
| XOR2, total | 2,949 | 2,185 (−25.9 %) |
| Constant products | 1,667 | 165 |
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
