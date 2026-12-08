# Changelog

All notable changes are listed here. The format follows [Keep a Changelog](https://keepachangelog.com/).

## [Unreleased]
### Added
- Open-source VLSI flow (`flow/`, `flow/README.md`): Verilator lint with waivers (5 configurations), Verible lint,
  Verilator simulation (`--binary --timing`), FST waveforms for Icarus and Verilator, Yosys + ABC synthesis of the
  four variants with a report (cells, XOR, flip-flops, depth, transistors), sky130 standard-cell mapping with
  optional OpenSTA, Yosys SAT equivalence proofs of Mod 1, SymbiYosys bounded proofs (F1-F10) under arbitrary
  faults, experimental OpenLane 2 RTL-to-GDS.
- CI workflow `eda.yml` (OSS CAD Suite; advisory until `EDA_BLOCKING=true`), manual `rtl2gds.yml`.
- Docker image now bundles the OSS CAD Suite and Verible.
- Sayantan Mandal as co-author and maintainer (README, CITATION.cff, pyproject.toml, LICENSE).
- Two-maintainer workflow: CODEOWNERS review rule, branch-protection recipe, branch naming, pair-commit trailers (CONTRIBUTING.md).
- `.mailmap` and `scripts/fix_authorship.sh` to put real author emails on the history before the first push.
### Changed
- The repository no longer stores a local git identity; each maintainer uses their own.

## [1.1.0] - 2026-12-07
### Added
- `docs/theory.md`: lemmas and theorems (detection guarantee, recovery, exact double-error miscorrection rate) with proofs.
- Experiments framework (`experiments/`): seeded YAML configs E1-E5, parallel runner with provenance, Wilson intervals, figures.
- Model: `Fault` objects for four state registers (syndrome, corrected word, claim, location); vectorised evaluator `rs_ssec.fast`.
- `verif/sva`: 19 port-level assertions and 23 covers, bound with `make sim-sva`.
- `verif/cocotb`: constrained-random bench with model scoreboard and coverage closure.
- `scripts/xor_budget.py`: structural gate budget computed from the field.
- IP datasheet, verification plan (L0-L6), related work, ARTIFACT.md, CODEOWNERS.
- Dockerfile, dev container, pre-commit, ruff; CI matrix (Python 3.9/3.12, ruff, experiments, Icarus, cocotb, Verilator); release workflow.
### Changed
- Testbenches moved to `verif/tb/`.
- Model position decode now follows the RTL (highest set bit of L) under multi-bit location faults.

## [1.0.0] - 2026-12-07
### Added
- Paper-wise inverse-free decoder `rs_ssec_decoder` (Kwon et al., TVLSI 2026), parameterised for RS(19,17) and RS(29,27).
- Mod 1: shared constant-multiplier network (Paar greedy CSE), generated and exhaustively verified: 1,667 -> 165 XOR2.
- Mods 2 and 3: self-checking decoder `rs_ssec_decoder_ft` with output syndrome check, clear-and-re-decode, seven status flags and counters.
- Bit-accurate Python reference model (`model/rs_ssec`) with pytest suite covering every testbench vector.
- Self-checking testbenches: 100 + 150 baseline vectors, 584-word fault-injection test, HBM3 field-polynomial check.
- Icarus/xsim regression runner, Vivado project and OOC synthesis scripts, CI workflow.
- IEEE-style figures (TikZ sources), simulation waveforms, paper PDF.
