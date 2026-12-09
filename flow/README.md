# Open-source VLSI flow

Everything here runs with free tools: the [OSS CAD Suite](https://github.com/YosysHQ/oss-cad-suite-build)
(Yosys, SymbiYosys, Yices, Verilator, Icarus Verilog, GTKWave), [Verible](https://github.com/chipsalliance/verible),
and optionally OpenSTA / [OpenLane 2](https://github.com/efabless/openlane2) for the SkyWater 130 nm PDK.
CI runs the same scripts (`.github/workflows/eda.yml`).

| Stage | Tool | Command | What it establishes | Output |
|---|---|---|---|---|
| Lint | Verilator `-Wall` | `make lint` | both tops, 5 parameter sets, warning-free (waivers in `lint/verilator.vlt`) | `build/lint/verilator/` |
| Style lint | Verible | `make lint-verible` | style and structure of hand-written RTL, SVA and formal code | `build/lint/verible.log` |
| Simulation | Icarus Verilog | `make sim` | the 4 vector testbenches pass | `build/sim/iverilog/` |
| Simulation | Verilator 5 (`--binary --timing`) | `make sim-verilator` | same 4 testbenches, second simulator | `build/sim/verilator/` |
| Waveforms | Icarus / Verilator + GTKWave | `make waves TB=… SIM=…` | FST dump of a whole testbench | `build/sim/<sim>/<tb>.fst` |
| Random sim | cocotb + Icarus/Verilator | `make cocotb` | cycle-level scoreboard vs model, coverage closure | `verif/cocotb/results.xml` |
| Equivalence | Yosys `sat` | `make equiv` | **proof over all inputs** that Mod 1 (CSE) equals the paper's multipliers: bank, cell array, whole decoder | `build/equiv/` |
| Formal | SymbiYosys + Yices | `make formal` | bounded proofs (depth 20) of protocol, latency, flag, counter properties under **any input and any injected fault**; codeword property; covers | `build/formal/` |
| Synthesis | Yosys + ABC | `make synth-yosys` | cells, XOR/XNOR, flip-flops, logic depth, transistor estimate for the 4 variants | `build/synth/yosys/summary.md` |
| Std-cell mapping | Yosys + ABC + sky130 Liberty | `make sky130` | area in µm² on sky130_fd_sc_hd; OpenSTA timing if `sta` is installed | `build/synth/yosys/*/stat_lib.txt`, `sta_summary.md` |
| RTL-to-GDS | OpenLane 2 | `make openlane` | **experimental** floorplan → GDS on sky130 (Docker, ~10 GB) | `flow/openlane/runs/` |

`make oss` runs lint, both simulators, synthesis, equivalence and formal in one go.

## Install

```bash
# OSS CAD Suite (Linux x64), see the releases page for the newest date
curl -fsSL -o oss.tgz https://github.com/YosysHQ/oss-cad-suite-build/releases/download/<date>/oss-cad-suite-linux-x64-<date-no-dashes>.tgz
tar xzf oss.tgz -C ~/tools && export PATH=$HOME/tools/oss-cad-suite/bin:$PATH
# or everything at once
make docker && docker run --rm -v "$PWD":/work -w /work rs-ssec-dev make oss
```

The SkyWater Liberty file is found through `$LIBERTY`, then `$PDK_ROOT` (open_pdks/volare layout), and
otherwise downloaded from the public `google/skywater-pdk-libs-sky130_fd_sc_hd` repository by
`sky130/fetch_liberty.sh`.

## Layout

```
flow/
├── common.sh               shared helpers: RTL file list, tool checks, CI job summaries
├── lint/                   run_verilator_lint.sh, verilator.vlt (waivers), run_verible.sh, verible.rules
├── synth/                  run_yosys.sh, variants.txt (same 4 runs as Vivado), report.py
├── equiv/                  equiv_miters.v (3 miters), run_equiv.sh
├── formal/                 rs_ssec_ft.sby (5 tasks), run_sby.sh   (harness: verif/formal/)
├── sky130/                 fetch_liberty.sh, run_sky130.sh, sta.tcl
└── openlane/               config.json, run_openlane.sh  (experimental)
```

## Notes on the methods

* **Equivalence vs simulation.** `make equiv` does not test vectors. It asks a SAT solver whether *any* input
  makes the two implementations differ, and passes only if none exists (2¹⁶ inputs for the bank, 2³² for the
  cell array, 2³⁰⁴ for the decoder). It complements the generator's own exhaustive simulation of the bank.
* **Bounded formal.** The FSM returns to IDLE after every word and a word takes at most 8 cycles, so depth 20
  covers reset plus two complete transactions including a retry. The properties are restated from
  `verif/sva` as immediate assertions because open-source Yosys supports only a subset of concurrent SVA.
  Unbounded proof (k-induction) would need extra invariants linking the harness to the FSM state.
* **Synthesis numbers.** Yosys/ABC re-optimise the XOR networks, so their XOR count is the realistic
  figure. The structural count from `scripts/xor_budget.py` is the architectural one. Both are reported.

## Status

These scripts were written and dry-run against stub tools (argument passing, file lists, report parsing,
CI summaries). Their first real run happens in CI. Until all jobs are green, the EDA workflow is advisory;
set the repository variable `EDA_BLOCKING=true` to make it blocking.

## Elaboration and coverage

- `make elab`: strict SystemVerilog elaboration with **slang** (yosys-slang plugin, part of the
  OSS CAD Suite) of both top levels in all five configurations. This is the open-source
  counterpart of the elaboration step of a commercial simulator (VCS `vcs`, Xcelium `xmelab`).
- `make cov`: every regression testbench built with `verilator --coverage`, merged, filtered to
  `rtl/`. Report in `build/cov/`: `summary.md` (line coverage per file), `annotated/` (RTL with
  hit counts; `%000000` = never exercised), `html/index.html` (needs `lcov`).
  `MIN_LINE=90 make cov` fails below 90 % line coverage.

## Logs

Every `make` task prints its full output live in the terminal **and** writes it to
`logs/<RUN_ID>/` (git-ignored, never committed):

```
logs/latest -> 20261209-091500/
    index.tsv              task, PASS/FAIL, exit code, seconds, log file
    lint.log               everything the task printed, with header (command, commit, time) and footer (exit code, duration)
    lint/build/lint/...    copies of the per-tool logs the task wrote (one per testbench / variant / proof / sby task)
    sim.log  sim/...  synth-yosys.log  equiv.log  formal.log  ...
```

One `make` command is one run, so `make oss` collects all its tasks in one folder and ends
with a PASS/FAIL table. `make logs` shows that table for the newest run.
`VERBOSE=0` shows only the pass/fail lines on screen (the logs stay complete); `NO_LOG=1`
skips the log files. In CI the same targets run, the output appears in the job log, and
`logs/ci/` is uploaded as a `logs-<job>` artifact on every run, pass or fail.

## Equivalence engines

`make equiv` proves each miter's `mismatch` output constant 0 (flow/equiv/equiv_miters.v).
Default `ENGINE=auto`: Yosys flattens the miter to an AIG and **ABC `iprove`** proves it
(SAT sweeping merges equal internal nodes first, so the XOR-heavy CSE logic collapses);
if ABC errors or gives up, **Yosys `sat`** is tried; a counterexample is never retried.
`ENGINE=abc` / `ENGINE=sat` force one engine, `TIMEOUT=<s>` overrides the per-check limit.
Per-engine logs: `build/equiv/<check>.{abc,sat}.log`; the AIG is kept as `<check>.aig`.
