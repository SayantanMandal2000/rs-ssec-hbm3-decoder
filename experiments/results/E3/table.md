# E3: Single-bit upsets in every state register (model-level fault sites)

| Fault model | Decoder | correct | recovered | DUE | SDC |
|---|---|---:|---:|---:|---:|
| syndrome {S1,S2}, transient | proposed | 0.00 % [0.00, 0.02] | 100.00 % [99.98, 100.00] | 0.00 % [0.00, 0.02] | 0.00 % [0.00, 0.02] |
| syndrome {S1,S2}, transient | reference | 0.00 % [0.00, 0.02] | 0.00 % [0.00, 0.02] | 99.97 % [99.93, 99.99] | 0.03 % [0.01, 0.07] |
| syndrome {S1,S2}, permanent | proposed | 0.00 % [0.00, 0.02] | 0.00 % [0.00, 0.02] | 100.00 % [99.98, 100.00] | 0.00 % [0.00, 0.02] |
| syndrome {S1,S2}, permanent | reference | 0.00 % [0.00, 0.02] | 0.00 % [0.00, 0.02] | 99.98 % [99.96, 99.99] | 0.01 % [0.01, 0.04] |
| corrected word, transient | proposed | 0.00 % [0.00, 0.02] | 100.00 % [99.98, 100.00] | 0.00 % [0.00, 0.02] | 0.00 % [0.00, 0.02] |
| corrected word, transient | reference | 10.70 % [10.28, 11.14] | 0.00 % [0.00, 0.02] | 0.00 % [0.00, 0.02] | 89.30 % [88.86, 89.72] |
| corrected word, permanent | proposed | 0.00 % [0.00, 0.02] | 0.00 % [0.00, 0.02] | 100.00 % [99.98, 100.00] | 0.00 % [0.00, 0.02] |
| corrected word, permanent | reference | 10.84 % [10.42, 11.28] | 0.00 % [0.00, 0.02] | 0.00 % [0.00, 0.02] | 89.16 % [88.72, 89.58] |
| claim {ne,ue}, transient | proposed | 50.08 % [49.38, 50.77] | 49.93 % [49.23, 50.62] | 0.00 % [0.00, 0.02] | 0.00 % [0.00, 0.02] |
| claim {ne,ue}, transient | reference | 50.08 % [49.38, 50.77] | 0.00 % [0.00, 0.02] | 49.93 % [49.23, 50.62] | 0.00 % [0.00, 0.02] |
| claim {ne,ue}, permanent | proposed | 49.38 % [48.69, 50.07] | 0.00 % [0.00, 0.02] | 50.62 % [49.93, 51.31] | 0.00 % [0.00, 0.02] |
| claim {ne,ue}, permanent | reference | 49.38 % [48.69, 50.07] | 0.00 % [0.00, 0.02] | 50.62 % [49.93, 51.31] | 0.00 % [0.00, 0.02] |
| location L, transient | proposed | 100.00 % [99.98, 100.00] | 0.00 % [0.00, 0.02] | 0.00 % [0.00, 0.02] | 0.00 % [0.00, 0.02] |
| location L, transient | reference | 100.00 % [99.98, 100.00] | 0.00 % [0.00, 0.02] | 0.00 % [0.00, 0.02] | 0.00 % [0.00, 0.02] |
| location L, permanent | proposed | 100.00 % [99.98, 100.00] | 0.00 % [0.00, 0.02] | 0.00 % [0.00, 0.02] | 0.00 % [0.00, 0.02] |
| location L, permanent | reference | 100.00 % [99.98, 100.00] | 0.00 % [0.00, 0.02] | 0.00 % [0.00, 0.02] | 0.00 % [0.00, 0.02] |

20,000 words per fault model; 95 % Wilson intervals in brackets.

* **correct**: verified, data correct, no fault flag (fault masked or absent)
* **recovered**: fault detected and corrected by re-decoding; data verified and correct
* **DUE**: detected unrecoverable: output not verified (flagged to the system)
* **SDC**: silent data corruption: output marked verified but data wrong
