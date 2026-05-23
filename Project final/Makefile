# =============================================================================
# FINAL SUBMISSION Makefile — WINDOWS VERSION (CMD NATIVE)
# =============================================================================

SHELL = cmd.exe

# ---- Variables --------------------------------------------------------------
TEST ?= sanity_test
SEED ?= 1
WAVES ?= 0

# RTL Sources
DUT_SRCS ?= rtl/spi_core.sv rtl/apb_regfile.sv rtl/spi_master.sv
DUT_SRC  ?=
EFF_DUT_SRCS = $(if $(strip $(DUT_SRC)),$(DUT_SRC),$(DUT_SRCS))

# Regression tests
REGRESSION_TESTS = \
  Whole_test \

REGRESSION_SEEDS ?= 1
BONUS_TEST ?= ral_hw_reset_test

# Include directories
INC_DIRS = +incdir+. +incdir+env +incdir+tb +incdir+sequences +incdir+tests +incdir+assertions

# Interfaces and wrapper
IF_SRCS = \
  tb/apb_if.sv \
  tb/spi_if.sv \
  tb/dut_wrapper.sv

# Assertions
ASSERT_SRCS = \
  assertions/spi_sva.sv \
  assertions/spi_core_sva.sv

# Testbench sources
TB_SRCS = \
  tb/apb_master_bfm.sv \
  tb/spi_slave_bfm.sv \
  tb/tb_top.sv

# Tool flags
VLOG_FLAGS = -sv -timescale=1ns/1ps +acc=rn +define+SIM $(INC_DIRS)

# Compile coverage only on DUT
COV_COMP = +cover=bcestf

# Enable coverage database during simulation
COV_SIM = -coverage

ifeq ($(WAVES),1)
RUN_DO_CMD = "log -r /*; coverage save -onexit cov_$(TEST)_$(SEED).ucdb; run -all; quit -f"
else
RUN_DO_CMD = "coverage save -onexit cov_$(TEST)_$(SEED).ucdb; run -all; quit -f"
endif

# ---- Targets ----------------------------------------------------------------

.PHONY: compile run run_nocompile regress run_bonus cov clean

compile:
	@if not exist build mkdir build
	vlib work

	@echo Compiling interfaces and wrapper without code coverage
	vlog $(VLOG_FLAGS) $(IF_SRCS)

	@echo Compiling DUT with code coverage
	vlog $(VLOG_FLAGS) $(COV_COMP) $(EFF_DUT_SRCS)

	@echo Compiling assertions and testbench without code coverage
	vlog $(VLOG_FLAGS) $(ASSERT_SRCS) $(TB_SRCS)

run: compile
	vsim -quiet -c work.tb_top $(COV_SIM) -do $(RUN_DO_CMD) +TESTNAME=$(TEST) +UVM_TESTNAME=$(TEST) +SEED=$(SEED)

run_nocompile:
	vsim -quiet -c work.tb_top $(COV_SIM) -do $(RUN_DO_CMD) +TESTNAME=$(TEST) +UVM_TESTNAME=$(TEST) +SEED=$(SEED)

regress: compile
	@for %%t in ($(REGRESSION_TESTS)) do ( \
	  for /L %%s in (1,1,$(REGRESSION_SEEDS)) do ( \
	    echo ======================================================== & \
	    echo === Running %%t [seed=%%s] & \
	    echo ======================================================== & \
	    $(MAKE) run_nocompile TEST=%%t SEED=%%s WAVES=0 \
	  ) \
	)

run_bonus: compile
	$(MAKE) run_nocompile TEST=$(BONUS_TEST) SEED=$(SEED)

cov:
	@if not exist build mkdir build
	powershell -NoProfile -Command "$$files = Get-ChildItem -Name 'cov_*.ucdb'; if ($$files.Count -eq 0) { Write-Host 'ERROR: No cov_*.ucdb files found. Run make run or make regress first.'; exit 1 } else { & vcover merge -out build/merged.ucdb $$files }"
	vcover report -details build/merged.ucdb > coverage_report.txt
	@echo ========================================================
	@echo Coverage report written to: coverage_report.txt
	@echo ========================================================

clean:
	@if exist work rmdir /s /q work
	@if exist build rmdir /s /q build
	@del /q /f *.ucdb *.wlf *.vstf *.log transcript coverage_report.txt 2>nul || type nul > nul


