# E2: Monte Carlo fault campaign at the RTL injection point (syndrome register)

| Fault model | Decoder | correct | recovered | DUE | SDC |
|---|---|---:|---:|---:|---:|
| SEU, 1 bit, transient | proposed | 0.00 % [0.00, 0.01] | 100.00 % [99.99, 100.00] | 0.00 % [0.00, 0.01] | 0.00 % [0.00, 0.01] |
| SEU, 1 bit, transient | reference | 0.00 % [0.00, 0.01] | 0.00 % [0.00, 0.01] | 99.98 % [99.97, 99.99] | 0.02 % [0.01, 0.03] |
| random mask, transient | proposed | 0.00 % [0.00, 0.01] | 100.00 % [99.99, 100.00] | 0.00 % [0.00, 0.01] | 0.00 % [0.00, 0.01] |
| random mask, transient | reference | 0.00 % [0.00, 0.01] | 0.00 % [0.00, 0.01] | 99.98 % [99.96, 99.99] | 0.02 % [0.01, 0.04] |
| random mask, permanent | proposed | 0.00 % [0.00, 0.01] | 0.00 % [0.00, 0.01] | 100.00 % [99.99, 100.00] | 0.00 % [0.00, 0.01] |
| random mask, permanent | reference | 0.00 % [0.00, 0.01] | 0.00 % [0.00, 0.01] | 99.99 % [99.97, 99.99] | 0.01 % [0.01, 0.03] |

50,000 words per fault model; 95 % Wilson intervals in brackets.

* **correct**: verified, data correct, no fault flag (fault masked or absent)
* **recovered**: fault detected and corrected by re-decoding; data verified and correct
* **DUE**: detected unrecoverable: output not verified (flagged to the system)
* **SDC**: silent data corruption: output marked verified but data wrong
