# Experiments

Each experiment is a YAML file in `configs/`. Run them with

```bash
make experiments          # all, full size (~1.5 min on 2 cores)
make experiments-quick    # 1/50 size smoke test (seconds)
python3 experiments/run.py E3          # one experiment
make plots                # figures -> docs/figures/experiments/
```

Outputs go to `results/<ID>/summary.json` and `table.md`. The JSON file holds the
counts, the rates with 95 % Wilson intervals, the full config, the runtime and the
provenance (git commit, dirty flag, Python/NumPy versions, platform, UTC time).
Results depend only on the config and seed, not on the number of worker processes.

| ID | Question | Method | Size |
|---|---|---|---|
| E1 | Does the model reproduce the RTL fault test? | model on the 584 TB words | 584 |
| E2 | Detection and recovery at the RTL injection point | Monte Carlo, syndrome-register faults (SEU, random mask, permanent) | 3 × 50k words |
| E3 | Which register faults are covered? | single-bit upsets in syndrome, corrected-word, claim and location registers | 8 × 20k words |
| E4 | How often is a multi-symbol error miscorrected undetectably? | vectorised syndrome model, compared with the exact formula | 9 × 10⁷ patterns |
| E5 | What does a 19-way search buy and cost? | parity-error words, generator gate counts | 2 × 20k words |

## Outcome taxonomy

| Outcome | Meaning |
|---|---|
| correct | verified, data correct, no fault flag (fault masked or absent) |
| recovered | fault detected, retry verified, data correct |
| DUE | *detected unrecoverable error*: not verified, flagged to the system |
| SDC | *silent data corruption*: marked verified but data wrong |

`proposed` is `rs_ssec_decoder_ft` with `ENABLE_CHECK=1`; `reference` is the same core
with `ENABLE_CHECK=0` (paper-like, but with an uncorrectable flag).

## Model-level vs RTL-level

E2 uses the fault point that exists in the RTL (`inj_mask`) and is equivalent to the
584-word RTL test (E1). E3's other sites (corrected-word, claim, location
registers) are injected in the bit-accurate model only. The RTL has no port
for them.
