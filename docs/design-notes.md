# Design notes and limitations

* **17-way search.** As in the base paper, only the 17 data positions are searched.
  A parity-symbol error is reported `uncorrectable` with the data intact.
  `NPOS = 19` corrects it at +24 XOR2 (shared network); regenerate the testbench
  with `python3 scripts/gen_ft_tb.py --npos 19`.
* **Fault model.** The RTL injection port hits the syndrome register. The model
  (`rs_ssec.Fault`) also injects into the corrected-word, claim and location
  registers (experiment E3). Faults inside the checker's own syndrome block are not
  modelled yet. Such a fault can only cause a false alarm or a missed check, never
  wrong data on its own.
* **Unprotected status.** `out_L`, `out_pos` and the `no_error`/`corrected`
  distinction do not feed the check. E3 shows that upsets there never corrupt data
  but can mis-report them. A parity bit on `L_r`/`ne_r`, or deriving both from S′,
  would close this gap.
* **Miscorrection.** A double error that looks exactly like a single error at
  another position is miscorrected into a valid codeword; no d = 3 decoder can
  detect it (1 of 400 erroneous outcomes in the golden run).
* **Latency.** Words that are faulty or uncorrectable are decoded twice (8 clocks).
  A clean or correctable word always takes 4.
* **Registers.** 1,366 flip-flops as written; sharing the input buffer with the
  output registers would roughly halve this.
* **Cost figures are structural counts**, not synthesis results. Synthesis
  usually recovers some sharing on its own, so the real area gap will be smaller.
* **Field polynomial.** `GF16_POLY` (in `rtl/gf16_func.vh`) can be overridden; the
  generated CSE banks exist only for 0x1100B and fall back automatically otherwise.
