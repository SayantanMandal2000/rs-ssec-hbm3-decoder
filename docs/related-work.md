# Related work and positioning

| Topic | Work | Relation to this repository |
|---|---|---|
| RS codes | Reed and Solomon, 1960 | code family used here |
| Memory ECC | Chen and Hsiao, *IBM J. R&D*, 1984 | symbol codes for memory; motivates SSEC over bit-level SEC-DED |
| Field failures | Sridharan and Liberty, SC 2012 | multi-bit and chip-level DRAM faults are common in the field |
| HBM3 | JEDEC JESD238, 2022 | target interface |
| Single-error RS decoding | Lin and Costello, *Error Control Coding*, 2004 | textbook location S₂/S₁ needs a GF division |
| GF inversion cost | Morii and Kasahara, *IEICE*, 1989 | why avoiding the inverse matters at m = 16 |
| **Base design** | **Kwon et al., *IEEE TVLSI* 34(8), 2026** | inverse-free 17-way search; reproduced as `rs_ssec_decoder` |
| Constant multiplication | Paar, ISIT 1997 | greedy CSE used by Mod 1 |
| Fault-detecting RS decoders | Gao et al., 2021 (RS erasure decoders with fault detection) | same idea as Mod 2: re-check the decoder output |

**What is new here.** The base paper optimises area and delay but trusts its own
output. This work combines three things on the same inverse-free core:

* shared constant logic (Mod 1);
* an output consistency check with a proof that it catches any decoder fault on
  words with at most one bad symbol (Mod 2, Theorems 1–2);
* a retry that turns transient faults into corrected words (Mod 3).

On the analysis side, it gives an exact miscorrection formula for random double
errors and checks it at 10⁷ samples per point.
