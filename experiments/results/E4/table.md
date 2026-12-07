# E4: Miscorrection of multi-symbol errors, measured vs exact theory

| Code | NPOS | Error weight | Miscorrection (measured) | Theory | Ratio |
|---|---:|---:|---:|---:|---:|
| RS(19,17) | 17 | 2 | 2.261e-04 [2.17e-04, 2.36e-04] | 2.321e-04 | 0.974 |
| RS(19,17) | 17 | 3 | 2.609e-04 [2.51e-04, 2.71e-04] | 2.594e-04 | 1.006 |
| RS(19,17) | 17 | 4 | 2.619e-04 [2.52e-04, 2.72e-04] | 2.594e-04 | 1.010 |
| RS(19,17) | 19 | 2 | 2.662e-04 [2.56e-04, 2.77e-04] | 2.594e-04 | 1.026 |
| RS(19,17) | 19 | 3 | 2.971e-04 [2.87e-04, 3.08e-04] | 2.899e-04 | 1.025 |
| RS(19,17) | 19 | 4 | 2.842e-04 [2.74e-04, 2.95e-04] | 2.899e-04 | 0.980 |
| RS(29,27) | 27 | 2 | 3.755e-04 [3.64e-04, 3.88e-04] | 3.836e-04 | 0.979 |
| RS(29,27) | 27 | 3 | 4.082e-04 [3.96e-04, 4.21e-04] | 4.120e-04 | 0.991 |
| RS(29,27) | 27 | 4 | 4.121e-04 [4.00e-04, 4.25e-04] | 4.120e-04 | 1.000 |

10,000,000 random error patterns per row. Every other pattern is flagged uncorrectable by the proposed decoder (DUE); the paper-wise RTL has no uncorrectable output, so all of them leave it silently wrong.
Fast path vs bit-level model: 3000/3000 agree.
