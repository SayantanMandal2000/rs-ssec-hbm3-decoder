# Contributing

## Ground rules

1. **The model is the golden reference.** Any change to RTL behaviour needs the
   matching change in `model/rs_ssec/` and in the generators under `scripts/`, plus a
   test. Behaviour changes without a model change are rejected.
2. **Never edit generated files by hand**: `rtl/gf16_cmul_bank_cse_p*.v`,
   `verif/tb/tb_rs_ssec_decoder_ft.v`, `verif/tb/tb_rs_ssec_decoder_29_27.v`, `results/*`,
   `experiments/results/*`. Regenerate them with `make gen results experiments plots`.
3. **Numbers in docs come from scripts.** If you quote a figure, it must be produced
   by `scripts/`, `experiments/` or a test.

## Workflow

```bash
make install && pre-commit install
git switch -c feature/<topic>
# ... change ...
make lint-py test-all sim          # required
make cocotb                        # required for RTL changes
make sim-sva                       # if Vivado is available
```

Use [Conventional Commits](https://www.conventionalcommits.org/) (`feat(rtl): …`, `fix(model): …`, `docs: …`).
Bump the version in `pyproject.toml` and `CHANGELOG.md`, and tag `vX.Y.Z` to release.

## Style

* Verilog-2005 for synthesizable RTL; SystemVerilog only under `verif/`.
* 4-space indent, `snake_case`, one module per file, parameters in UPPER_CASE.
* Asynchronous active-low reset `rst_n`; every register reset.
* Python: ruff (lint + format), type hints for public functions.
