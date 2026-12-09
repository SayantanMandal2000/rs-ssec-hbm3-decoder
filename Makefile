# RS(19,17) SSEC decoder for HBM3 - developer entry points.  `make help` lists targets.
PY      ?= python3
PART    ?= xc7a100tcsg324-1
TOPS    := rs_ssec_decoder rs_ssec_decoder_ft
RTL     := $(shell grep -v '^\s*//' rtl/rtl.f | grep -v '^+incdir')
IMAGE   ?= rs-ssec-dev
# Every task below shows its full output live AND keeps a log under logs/<RUN_ID>/ (git-ignored).
# One make invocation = one RUN_ID, so `make oss` puts all its tasks in one folder; logs/latest
# points at the newest. VERBOSE=0: only pass/fail lines on screen. NO_LOG=1: no log files.
ifndef RUN_ID
RUN_ID  := $(shell date +%Y%m%d-%H%M%S)
endif
export RUN_ID VERBOSE NO_LOG
LOG     := bash scripts/logrun.sh

.PHONY: help install test test-all elab cov lint lint-verible lint-py fmt gen sim sim-verilator sim-xsim sim-sva waves cocotb \
        logs synth-yosys sky130 formal equiv oss openlane experiments experiments-quick plots results reproduce synth \
        project figures docker clean

help:              ## show this help
	@grep -E '^[a-z0-9-]+:.*##' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-18s %s\n", $$1, $$2}'

# ------------------------------------------------------------------ Python model
install:           ## install the model with all extras (test, experiments, cocotb, dev tools)
	$(PY) -m pip install -e ".[dev]"

test:              ## fast model tests: field, codec, every testbench vector, theorems, headline numbers
	@$(LOG) test -- $(PY) -m pytest -m "not slow"

test-all:          ## all model tests incl. generated-file freshness
	@$(LOG) test-all -- $(PY) -m pytest

lint-py:           ## ruff lint + format check
	@$(LOG) lint-py -- sh -c 'ruff check . && ruff format --check .'

fmt:               ## auto-format Python
	ruff format . && ruff check --fix .

# ------------------------------------------------------------------ RTL
gen:               ## regenerate CSE banks and generated testbenches
	$(PY) scripts/gen_cse_bank.py --npos 17 --out rtl/gf16_cmul_bank_cse_p17.v
	$(PY) scripts/gen_cse_bank.py --npos 19 --out rtl/gf16_cmul_bank_cse_p19.v
	$(PY) scripts/gen_ft_tb.py > verif/tb/tb_rs_ssec_decoder_ft.v
	$(PY) scripts/gen_vectors.py --n 29 --k 27 > verif/tb/tb_rs_ssec_decoder_29_27.v

lint:              ## Verilator -Wall lint, both tops, 5 configurations (LINT_STRICT=0: warnings only)
	@$(LOG) lint -- flow/lint/run_verilator_lint.sh

elab:              ## strict SystemVerilog elaboration (slang), both tops, 5 configurations
	@$(LOG) elab -- bash flow/elab/run_slang.sh

cov:               ## RTL code coverage (Verilator) over the regression -> build/cov/{summary.md,html/}
	@$(LOG) cov -- bash flow/cov/run_cov.sh

lint-verible:      ## Verible style lint of hand-written RTL / SVA / formal code
	@$(LOG) lint-verible -- flow/lint/run_verible.sh

sim:               ## vector regression, Icarus Verilog
	@$(LOG) sim -- sim/run.sh -t iverilog

sim-verilator:     ## vector regression, Verilator (--binary --timing)
	@$(LOG) sim-verilator -- sim/run.sh -t verilator

waves:             ## FST waveform of one testbench (TB=..., SIM=iverilog|verilator) -> build/sim/<sim>/<tb>.fst
	@$(LOG) waves -- sim/run.sh --waves -t $(or $(SIM),verilator) $(or $(TB),tb_rs_ssec_decoder_ft)

sim-xsim:          ## same regression, Vivado xsim
	@$(LOG) sim-xsim -- sim/run.sh -t xsim

sim-sva:           ## xsim regression with the SVA checkers bound
	@$(LOG) sim-sva -- sim/run.sh -t xsim --sva

cocotb:            ## constrained-random cocotb bench vs the model (proposed + reference configs)
	@$(LOG) cocotb-proposed -- $(MAKE) -C verif/cocotb SIM=$(or $(SIM),icarus)
	@$(LOG) cocotb-reference -- $(MAKE) -C verif/cocotb SIM=$(or $(SIM),icarus) USE_CSE=0 ENABLE_CHECK=0 WORDS=1000

logs:              ## list logged runs and the task table of the newest one
	@ls -1t logs 2>/dev/null | grep -v latest | head -10 || echo "no logs yet"
	@RUN_ID=$$(readlink logs/latest 2>/dev/null) $(LOG) --summary

synth-yosys:       ## open-source synthesis of the four variants (Yosys + ABC) -> build/synth/yosys/summary.md
	@$(LOG) synth-yosys -- flow/synth/run_yosys.sh

sky130:            ## map to SkyWater 130 nm cells + OpenSTA timing if installed (PERIOD_NS=5)
	@$(LOG) sky130 -- flow/sky130/run_sky130.sh

formal:            ## SymbiYosys: bounded proofs of protocol/flag/latency/counter properties + covers
	@$(LOG) formal -- flow/formal/run_sby.sh $(TASKS)

equiv:             ## Yosys SAT proof that Mod 1 (CSE) is equivalent to the paper's multipliers
	@$(LOG) equiv -- bash flow/equiv/run_equiv.sh

oss:               ## whole open-source flow: elab, lint, sims (Icarus + Verilator), coverage, synth, equiv, formal
	@$(MAKE) -k elab lint sim sim-verilator cov synth-yosys equiv formal; rc=$$?; $(LOG) --summary; exit $$rc

openlane:          ## EXPERIMENTAL RTL-to-GDS on sky130 with OpenLane 2 (Docker, ~10 GB)
	flow/openlane/run_openlane.sh

synth:             ## Vivado OOC synthesis of all four variants (PART=...)
	vivado -mode batch -nojournal -nolog -source syn/vivado/synth_compare.tcl -tclargs $(PART)

project:           ## Vivado GUI project in build/vivado
	vivado -mode batch -nojournal -nolog -source sim/vivado_project.tcl -tclargs $(PART)

# ------------------------------------------------------------------ research artefacts
experiments:       ## run every experiment in experiments/configs (about 2 min on 2 cores)
	@$(LOG) experiments -- $(PY) experiments/run.py

experiments-quick: ## 1/50-size smoke run of every experiment
	@$(LOG) experiments-quick -- $(PY) experiments/run.py --quick

plots:             ## figures from experiment results -> docs/figures/experiments
	@$(LOG) plots -- $(PY) experiments/plot.py

results:           ## results/fault_injection_584.csv and results/summary.md
	@$(LOG) results -- $(PY) scripts/export_results.py

reproduce:         ## everything behind the claims in ARTIFACT.md (model side)
	@$(MAKE) -k test-all results experiments plots; rc=$$?; $(LOG) --summary; exit $$rc

figures:           ## rebuild architecture figures from TikZ (needs TeX Live)
	docs/figures/src/build.sh

# ------------------------------------------------------------------ environment
docker:            ## build the toolchain image (OSS CAD Suite: Yosys, SBY, Verilator, Icarus, solvers; Verible; Python)
	docker build -t $(IMAGE) .

clean:             ## remove build outputs
	rm -rf build .pytest_cache syn/vivado/reports .Xil *.jou *.log experiments/results/*_quick flow/openlane/runs
	rm -rf verif/cocotb/sim_build verif/cocotb/results*.xml $(HOME)/.cache/rs-ssec
	find . -name __pycache__ -type d -prune -exec rm -rf {} +
