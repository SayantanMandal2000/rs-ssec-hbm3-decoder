# Changelog

All notable changes are listed here. The format follows [Keep a Changelog](https://keepachangelog.com/).

## [1.0.0] - 2026-12-07
### Added
- Paper-wise inverse-free decoder `rs_ssec_decoder` (Kwon et al., TVLSI 2026), parameterised for RS(19,17) and RS(29,27).
- Mod 1: shared constant-multiplier network (Paar greedy CSE), generated and exhaustively verified: 1,667 -> 165 XOR2.
- Mods 2 and 3: self-checking decoder `rs_ssec_decoder_ft` with output syndrome check, clear-and-re-decode, seven status flags and counters.
- Bit-accurate Python reference model (`model/rs_ssec`) with pytest suite covering every testbench vector.
- Self-checking testbenches: 100 + 150 baseline vectors, 584-word fault-injection test, HBM3 field-polynomial check.
- Icarus/xsim regression runner, Vivado project and OOC synthesis scripts, CI workflow.
- IEEE-style figures (TikZ sources), simulation waveforms, paper PDF.
