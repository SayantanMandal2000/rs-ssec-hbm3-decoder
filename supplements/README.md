# Supplements: change history as patches

This folder records every change made to get the repository from release `v1.1.0` to a
green open-source flow, as numbered patch files with an explanation of each. It is
**documentation**: all of these changes are already in the repository. Read them to see
why a file looks the way it does, or what one fix changed on its own.

```
supplements/
├── README.md            this index
├── patches/             applied changes, in order (01 → 13)
└── superseded/          proposed but replaced by a later approach (not applied)
```

Applying `patches/01 … 13` in order on top of `v1.1.0` reproduces the current state of
every file they touch exactly (checked with a clean worktree).

## Index

| # | Patch | Problem | What changed | Files |
|---|---|---|---|---|
| 01 | `verilator-lint-clean` | Verilator `-Wall` warnings: function locals shadowing module signals, a width mismatch on the position output, one unused parameter in the generated CSE banks | `f_`-prefixed function locals, `k[4:0]` for the position, a justified waiver for the documentation-only `BANK_POLY` | `rtl/gf16_func.vh`, `rtl/rs_ssec_decoder_ft.v`, `flow/lint/verilator.vlt` |
| 02 | `ci-verible-verilator-sim-formal-sky130` | Four CI failures: Verible style rules for SystemVerilog applied to Verilog-2005; testbench instance named `ref` (an SV keyword) broke Verilator; `$past` used outside a clocked block broke SymbiYosys; the sky130 Liberty URL did not exist | `always-comb` rule off and a long SVA line wrapped; instances `u_dut`/`u_ref` (generator + regenerated TB); `f_rst_n_q` register instead of `$past`; Liberty from `PDK_ROOT`/volare, clean skip without one | `flow/lint/verible.rules`, `verif/sva/…`, `scripts/gen_ft_tb.py`, `verif/tb/tb_rs_ssec_decoder_ft.v`, `verif/formal/rs_ssec_ft_formal.sv`, `flow/sky130/*` |
| 03 | `ci-python310-cocotb-build-per-config` | Python 3.9 no longer exists on the Ubuntu 26.04 runner image; the cocotb reference run (`ENABLE_CHECK=0`) silently reused the `ENABLE_CHECK=1` netlist, so the model and RTL disagreed | Matrix 3.10/3.12, runners pinned to `ubuntu-24.04`, `fail-fast: false`; one cocotb build directory and results file per configuration | workflows, `pyproject.toml`, docs, `verif/cocotb/Makefile` |
| 04 | `spaces-in-path-verilator-sim` | Clone under `/mnt/d/BITS HYD …`: Verilator's generated Makefile cannot build in a path with spaces | Verilator objects go to `~/.cache/rs-ssec/…` when the repo path has spaces | `sim/run.sh` |
| 05 | `spaces-in-path-yosys-sby` | Same clone: Yosys split `read_verilog /mnt/d/BITS HYD …` at the spaces (`File 'HYD' not found`); SymbiYosys work dirs had the same problem | Flow scripts run from the repo root and write repo-relative paths; SBY uses a space-free alias of the repo | `flow/common.sh`, `flow/equiv/run_equiv.sh`, `flow/formal/run_sby.sh` |
| 06 | `equiv-per-check-limits-parallel-ci` | `evg19` equivalence timed out at 600 s and was reported like a failure | Per-check time limits (evg19: 3600 s), timeout reported as *inconclusive*, the five proofs as parallel CI jobs | `flow/equiv/run_equiv.sh`, `eda.yml` |
| 07 | `per-task-logging` | No record of what each run printed | `scripts/logrun.sh`: every `make` task streams live and keeps `logs/<run>/<task>.log` + tool logs + `index.tsv` + summary (`make logs`); tool output live by default (`VERBOSE`); CI runs the same `make` targets and uploads `logs-<job>` artifacts; `logs/` git-ignored | `scripts/logrun.sh`, `Makefile`, flow scripts, `sim/run.sh`, workflows |
| 08 | `cocotb-spaces-in-path` | cocotb's Makefile turned the absolute repo path into source paths, split at spaces (`No rule to make target 'HYD'`) | Relative RTL paths; cocotb build directory outside the repo when the path has spaces | `verif/cocotb/Makefile` |
| 09 | `cocotb-distro-icarus` | OSS CAD Suite `vvp` runs with its own older libraries and cannot load the system libpython (`undefined symbol XML_SetHashSalt16Bytes`) | cocotb prefers `/usr/bin/iverilog` (apt package) when installed | `verif/cocotb/Makefile` |
| 10 | `cocotb-per-icarus-version-build` | A `.vvp` compiled by Icarus 14 was reused by Icarus 12 (`VVP input file 14.0 can not be run with run time version 12.0`) | Build directory name includes the Icarus version; `make clean` also clears `~/.cache/rs-ssec` | `verif/cocotb/Makefile`, `Makefile` |
| 11 | `logrun-via-bash` | On an NTFS clone (WSL `/mnt/d`) git cannot record the executable bit, so `scripts/logrun.sh` was committed as 100644 and every `make` target failed on the Linux runners (`Permission denied`) while passing locally | The Makefile calls `bash scripts/logrun.sh` | `Makefile` |
| 12 | `slang-elaboration-and-coverage` | No strict elaboration check comparable to a commercial simulator's, no code coverage | `make elab`: slang (yosys-slang) elaboration of both tops in 5 configurations; `make cov`: Verilator line/toggle coverage over the regression, RTL only, `summary.md` + annotated sources + lcov HTML, `MIN_LINE` gate; two CI jobs with report artifacts | `flow/elab/run_slang.sh`, `flow/cov/run_cov.sh`, `Makefile`, `eda.yml`, `flow/README.md` |
| 13 | `equiv-abc-iprove-with-sat-fallback` | `evg19` (19 positions, 2^32 inputs) is too hard for one plain SAT call on XOR-heavy logic | Miters output `mismatch`; Yosys flattens each to an AIG and ABC `iprove` proves it constant 0 (SAT sweeping merges equal internal nodes first). `ENGINE=auto` falls back to Yosys `sat` if ABC errors or gives up, never on a counterexample; CI prints tool versions, 150 min budget, per-engine logs + scripts + AIGs as artifacts | `flow/equiv/*`, `Makefile`, `eda.yml`, `flow/README.md` |

### Superseded

| Patch | Why it was replaced |
|---|---|
| `superseded/ci-log-fetcher.patch` | A script that downloaded finished CI logs through the GitHub API with a personal token. Replaced by 07: every task now writes its own log locally and in CI, and CI uploads them as artifacts, so no token or download step is needed. |

## Reading and using the patches

```bash
# what a patch changes, file by file
git apply --stat supplements/patches/07-per-task-logging.patch
less supplements/patches/07-per-task-logging.patch      # "-" removed, "+" added

# is a patch's change present in this checkout? (no output = yes)
git apply --check -R supplements/patches/11-logrun-via-bash.patch

# replay the whole history on top of v1.1.0 in a scratch worktree
git worktree add /tmp/replay v1.1.0
cd /tmp/replay && for p in ../<repo>/supplements/patches/*.patch; do git apply "$p"; done
```

Several patches touch the same files (for example `Makefile`, `run_equiv.sh`, `eda.yml`),
so they only apply in order and only on top of the state before them. Patches are kept
byte-for-byte as they were applied; the authoritative current version of every file is the
file itself, not a patch.

## Adding a new supplement

1. Make the change on a feature branch and commit it.
2. Save it: `git format-patch -1 --stdout > supplements/patches/NN-short-name.patch`
   (or `git diff <before> <after> > …` for a range).
3. Add a row to the index above: problem, what changed, files.
4. Commit the patch file and the README row together.
