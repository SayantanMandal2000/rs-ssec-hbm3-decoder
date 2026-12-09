# cocotb testbench for rs_ssec_decoder_ft, scoreboarded against the Python model.
#   make                         Icarus, proposed configuration (USE_CSE=1 ENABLE_CHECK=1)
#   make ENABLE_CHECK=0 USE_CSE=0   paper-like reference configuration
#   make SIM=verilator           Verilator 5.x
#   make WORDS=20000 SEED=7      longer / different random run
# Relative on purpose: Make splits paths at spaces, so an absolute path would break a
# clone under e.g. "/mnt/d/My Classes/...". The simulator runs from this directory.
REPO          := ../..
SIM          ?= icarus
TOPLEVEL_LANG = verilog
USE_CSE      ?= 1
ENABLE_CHECK ?= 1
NPOS         ?= 17
WORDS        ?= 3000
SEED         ?= 2026

VERILOG_SOURCES = $(addprefix $(REPO)/rtl/, gf16_cmul.v gf16_cmul_bank_cse_p17.v gf16_cmul_bank_cse_p19.v \
                    rs_syndrome.v rs_ssec_err_vec_gen.v rs_ssec_decoder_ft.v)
TOPLEVEL            = rs_ssec_decoder_ft
MODULE              = test_rs_ssec_decoder_ft
COCOTB_TOPLEVEL     = $(TOPLEVEL)
COCOTB_TEST_MODULES = $(MODULE)

# Prefer the distro Icarus (apt install iverilog). The OSS CAD Suite's vvp runs with its
# own bundled libraries (e.g. an older libexpat), so it cannot load the system libpython
# that cocotb embeds: "libpython3.x.so: undefined symbol XML_SetHashSalt16Bytes".
ifneq ($(wildcard /usr/bin/iverilog),)
  ICARUS_BIN_DIR ?= /usr/bin
endif

ifeq ($(SIM),icarus)
  COMPILE_ARGS += -I$(REPO)/rtl -Prs_ssec_decoder_ft.USE_CSE=$(USE_CSE) \
                  -Prs_ssec_decoder_ft.ENABLE_CHECK=$(ENABLE_CHECK) -Prs_ssec_decoder_ft.NPOS=$(NPOS)
else ifeq ($(SIM),verilator)
  COMPILE_ARGS += -I$(REPO)/rtl -GUSE_CSE=$(USE_CSE) -GENABLE_CHECK=$(ENABLE_CHECK) -GNPOS=$(NPOS)
  EXTRA_ARGS   += -Wno-fatal
endif

# One build directory and one results file per configuration. cocotb only rebuilds
# when a source file changes, not when a parameter does, so a shared sim_build would
# run the second configuration on the first one's netlist (the Python model would then
# disagree with the RTL on every retried word).
CFG               := cse$(USE_CSE)_chk$(ENABLE_CHECK)_n$(NPOS)
# ...and per simulator build: a .vvp from one Icarus version cannot run on another
# ("VVP input file 14.0 can not be run with run time version 12.0").
ifeq ($(SIM),icarus)
  CFG             := $(CFG)_iv$(shell "$(or $(ICARUS_BIN_DIR),$(patsubst %/,%,$(dir $(shell command -v iverilog))))/iverilog" -V 2>/dev/null | head -1 | cksum | cut -c1-6)
endif
SIM_BUILD          = sim_build/$(SIM)_$(CFG)
# repo path with spaces: keep the build directory outside it (space-free) as well
ifneq ($(word 2,$(CURDIR)),)
  SIM_BUILD        = $(HOME)/.cache/rs-ssec/cocotb/$(shell printf '%s' "$(CURDIR)" | cksum | cut -d' ' -f1)/$(SIM)_$(CFG)
endif
COCOTB_RESULTS_FILE = results_$(SIM)_$(CFG).xml

export ENABLE_CHECK NPOS WORDS SEED COCOTB_RESULTS_FILE
export PYTHONPATH := $(CURDIR)/$(REPO)/model:$(PYTHONPATH)

include $(shell cocotb-config --makefiles)/Makefile.sim
