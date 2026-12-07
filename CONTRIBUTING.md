# Contributing

1. `make install` once, then work on a branch.
2. The Python model in `model/rs_ssec/` is the golden reference. Any change to RTL
   behaviour needs the matching change in the model and in the generators under `scripts/`.
3. Never edit generated files by hand (`rtl/gf16_cmul_bank_cse_p*.v`,
   `tb/tb_rs_ssec_decoder_ft.v`, `tb/tb_rs_ssec_decoder_29_27.v`, `results/*`): run `make gen results`.
4. Before opening a pull request: `make test-all` and `make sim` (or `make sim-xsim`) must pass.
5. Verilog style: Verilog-2005, 4-space indent, `snake_case`, one module per file,
   asynchronous active-low reset `rst_n`, parameters in UPPER_CASE.
