# RS(19,17) SSEC decoder for HBM3 - developer entry points.  `make help` lists targets.
PY      ?= python3
PART    ?= xc7a100tcsg324-1
TOPS    := rs_ssec_decoder rs_ssec_decoder_ft
RTL     := $(shell grep -v '^\s*//' rtl/rtl.f | grep -v '^+incdir')
IMAGE   ?= rs-ssec-dev

.PHONY: help install test test-all lint lint-verible lint-py fmt gen sim sim-verilator sim-xsim sim-sva waves cocotb \
        synth-yosys sky130 formal equiv oss openlane experiments experiments-quick plots results reproduce synth \
        project figures docker clean

help:              ## show this help
	@grep -E '^[a-z0-9-]+:.*##' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-18s %s\n", $$1, $$2}'

# ------------------------------------------------------------------ Python model
install:           ## install the model with all extras (test, experiments, cocotb, dev tools)
	$(PY) -m pip install -e ".[dev]"

test:              ## fast model tests: field, codec, every testbench vector, theorems, headline numbers
	$(PY) -m pytest -m "not slow"

test-all:          ## all model tests incl. generated-file freshness
	$(PY) -m pytest

lint-py:           ## ruff lint + format check
	ruff check . && ruff format --check .

fmt:               ## auto-format Python
	ruff format . && ruff check --fix .

# ------------------------------------------------------------------ RTL
gen:               ## regenerate CSE banks and generated testbenches
	$(PY) scripts/gen_cse_bank.py --npos 17 --out rtl/gf16_cmul_bank_cse_p17.v
	$(PY) scripts/gen_cse_bank.py --npos 19 --out rtl/gf16_cmul_bank_cse_p19.v
	$(PY) scripts/gen_ft_tb.py > verif/tb/tb_rs_ssec_decoder_ft.v
	$(PY) scripts/gen_vectors.py --n 29 --k 27 > verif/tb/tb_rs_ssec_decoder_29_27.v

lint:              ## Verilator -Wall lint, both tops, 5 configurations (LINT_STRICT=0: warnings only)
	flow/lint/run_verilator_lint.sh

lint-verible:      ## Verible style lint of hand-written RTL / SVA / formal code
	flow/lint/run_verible.sh

sim:               ## vector regression, Icarus Verilog
	sim/run.sh -t iverilog

sim-verilator:     ## vector regression, Verilator (--binary --timing)
	sim/run.sh -t verilator

waves:             ## FST waveform of one testbench (TB=..., SIM=iverilog|verilator) -> build/sim/<sim>/<tb>.fst
	sim/run.sh --waves -t $(or $(SIM),verilator) $(or $(TB),tb_rs_ssec_decoder_ft)

sim-xsim:          ## same regression, Vivado xsim
	sim/run.sh -t xsim

sim-sva:           ## xsim regression with the SVA checkers bound
	sim/run.sh -t xsim --sva

cocotb:            ## constrained-random cocotb bench vs the model (proposed + reference configs)
	$(MAKE) -C verif/cocotb SIM=$(or $(SIM),icarus)
	$(MAKE) -C verif/cocotb SIM=$(or $(SIM),icarus) USE_CSE=0 ENABLE_CHECK=0 WORDS=1000

synth-yosys:       ## open-source synthesis of the four variants (Yosys + ABC) -> build/synth/yosys/summary.md
	flow/synth/run_yosys.sh

sky130:            ## map to SkyWater 130 nm cells + OpenSTA timing if installed (PERIOD_NS=5)
	flow/sky130/run_sky130.sh

formal:            ## SymbiYosys: bounded proofs of protocol/flag/latency/counter properties + covers
	flow/formal/run_sby.sh $(TASKS)

equiv:             ## Yosys SAT proof that Mod 1 (CSE) is equivalent to the paper's multipliers
	flow/equiv/run_equiv.sh

oss:               ## whole open-source flow: lint, sims (Icarus + Verilator), synth, equiv, formal
	$(MAKE) lint sim sim-verilator synth-yosys equiv formal

openlane:          ## EXPERIMENTAL RTL-to-GDS on sky130 with OpenLane 2 (Docker, ~10 GB)
	flow/openlane/run_openlane.sh

synth:             ## Vivado OOC synthesis of all four variants (PART=...)
	vivado -mode batch -nojournal -nolog -source syn/vivado/synth_compare.tcl -tclargs $(PART)

project:           ## Vivado GUI project in build/vivado
	vivado -mode batch -nojournal -nolog -source sim/vivado_project.tcl -tclargs $(PART)

# ------------------------------------------------------------------ research artefacts
experiments:       ## run every experiment in experiments/configs (about 2 min on 2 cores)
	$(PY) experiments/run.py

experiments-quick: ## 1/50-size smoke run of every experiment
	$(PY) experiments/run.py --quick

plots:             ## figures from experiment results -> docs/figures/experiments
	$(PY) experiments/plot.py

results:           ## results/fault_injection_584.csv and results/summary.md
	$(PY) scripts/export_results.py

reproduce:         ## everything behind the claims in ARTIFACT.md (model side)
	$(MAKE) test-all results experiments plots

figures:           ## rebuild architecture figures from TikZ (needs TeX Live)
	docs/figures/src/build.sh

# ------------------------------------------------------------------ environment
docker:            ## build the toolchain image (OSS CAD Suite: Yosys, SBY, Verilator, Icarus, solvers; Verible; Python)
	docker build -t $(IMAGE) .

clean:             ## remove build outputs
	rm -rf build .pytest_cache syn/vivado/reports .Xil *.jou *.log experiments/results/*_quick flow/openlane/runs
	rm -rf verif/cocotb/sim_build verif/cocotb/results*.xml
	find . -name __pycache__ -type d -prune -exec rm -rf {} +
