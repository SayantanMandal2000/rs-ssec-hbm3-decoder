# cocotb testbench for rs_ssec_decoder_ft, scoreboarded against the Python model.
#   make                         Icarus, proposed configuration (USE_CSE=1 ENABLE_CHECK=1)
#   make ENABLE_CHECK=0 USE_CSE=0   paper-like reference configuration
#   make SIM=verilator           Verilator 5.x
#   make WORDS=20000 SEED=7      longer / different random run
REPO          := $(abspath ../..)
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

ifeq ($(SIM),icarus)
  COMPILE_ARGS += -I$(REPO)/rtl -Prs_ssec_decoder_ft.USE_CSE=$(USE_CSE) \
                  -Prs_ssec_decoder_ft.ENABLE_CHECK=$(ENABLE_CHECK) -Prs_ssec_decoder_ft.NPOS=$(NPOS)
else ifeq ($(SIM),verilator)
  COMPILE_ARGS += -I$(REPO)/rtl -GUSE_CSE=$(USE_CSE) -GENABLE_CHECK=$(ENABLE_CHECK) -GNPOS=$(NPOS)
  EXTRA_ARGS   += -Wno-fatal
endif

export ENABLE_CHECK NPOS WORDS SEED
export PYTHONPATH := $(REPO)/model:$(PYTHONPATH)

include $(shell cocotb-config --makefiles)/Makefile.sim
