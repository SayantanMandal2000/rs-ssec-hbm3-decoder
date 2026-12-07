# RS(19,17) SSEC decoder for HBM3 - developer entry points.  `make help` lists targets.
PY      ?= python3
PART    ?= xc7a100tcsg324-1
TOPS    := rs_ssec_decoder rs_ssec_decoder_ft
RTL     := $(shell grep -v '^\s*//' rtl/rtl.f | grep -v '^+incdir')

.PHONY: help install test test-all gen sim sim-xsim lint synth project results figures clean

help:            ## show this help
	@grep -E '^[a-z-]+:.*##' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-10s %s\n", $$1, $$2}'

install:         ## install the Python reference model (editable) with test deps
	$(PY) -m pip install -e ".[test]"

test:            ## fast model tests (field, codec, all testbench vectors, headline numbers)
	$(PY) -m pytest -m "not slow"

test-all:        ## all model tests, including the generated-file freshness checks
	$(PY) -m pytest

gen:             ## regenerate CSE banks and generated testbenches
	$(PY) scripts/gen_cse_bank.py --npos 17 --out rtl/gf16_cmul_bank_cse_p17.v
	$(PY) scripts/gen_cse_bank.py --npos 19 --out rtl/gf16_cmul_bank_cse_p19.v
	$(PY) scripts/gen_ft_tb.py > tb/tb_rs_ssec_decoder_ft.v
	$(PY) scripts/gen_vectors.py --n 29 --k 27 > tb/tb_rs_ssec_decoder_29_27.v

sim:             ## RTL regression with Icarus Verilog
	sim/run.sh -t iverilog

sim-xsim:        ## RTL regression with Vivado xsim
	sim/run.sh -t xsim

lint:            ## Verilator lint of both top levels
	@for t in $(TOPS); do echo "== $$t"; verilator --lint-only -Wall -Wno-DECLFILENAME -Wno-UNUSEDPARAM -Irtl --top-module $$t $(RTL) || exit 1; done

synth:           ## Vivado OOC synthesis of all four variants (PART=...)
	vivado -mode batch -nojournal -nolog -source syn/vivado/synth_compare.tcl -tclargs $(PART)

project:         ## create a Vivado GUI project in build/vivado
	vivado -mode batch -nojournal -nolog -source sim/vivado_project.tcl -tclargs $(PART)

results:         ## regenerate results/fault_injection_584.csv and results/summary.md
	$(PY) scripts/export_results.py

figures:         ## rebuild docs/figures from TikZ (needs TeX Live)
	docs/figures/src/build.sh

clean:           ## remove build outputs
	rm -rf build .pytest_cache syn/vivado/reports .Xil *.jou *.log
	find . -name __pycache__ -type d -prune -exec rm -rf {} +
