# Made-up project with the same interface as "make sim_debug" in a real project.
#   make sim_debug                        -> compile only
#   make sim_debug TEST_NAME=x SEED=1     -> compile and run
# SIM=questa is the default. SIM=verilator is for trying the flow without Questa.
SIM       ?= questa
TEST_NAME ?=
SEED      ?= 1
OUT       ?= build

INC  = tb tb/dv_common prompt tests
SRC  = tb/dv_common/dv_common_pkg.sv tb/demo_if.sv tb/demo_pkg.sv tb/generated_test_pkg.sv \
       rtl/demo_timer.sv rtl/demo_status_tx.sv tb/demo_sva.sv tb/tb_top.sv

.PHONY: sim_debug compile_questa run_questa compile_verilator run_verilator clean

ifeq ($(strip $(TEST_NAME)),)
sim_debug: compile_$(SIM)
else
sim_debug: run_$(SIM)
endif

compile_questa:
	@mkdir -p $(OUT)
	@test -d $(OUT)/work || vlib $(OUT)/work
	vlog -sv -timescale 1ns/1ps -work $(OUT)/work $(addprefix +incdir+,$(INC)) $(SRC)

run_questa: compile_questa
	vsim -c -lib $(OUT)/work tb_top +UVM_TESTNAME=$(TEST_NAME) -sv_seed $(SEED) -onfinish exit \
	  -do "run -all; quit -f"

# Verilator: VERILATOR and UVM_HOME come from the environment
VERILATOR ?= verilator
UVM_HOME  ?= $(HOME)/uvm
VFLAGS = --binary --timing --timescale 1ns/1ps --assert -j 0 --top-module tb_top --Mdir $(OUT)/obj -o sim \
         -Wno-lint -Wno-style -Wno-fatal --vpi +define+UVM_HDL_NO_DPI -CFLAGS "-O0 -DVL_DEBUG=0" -MAKEFLAGS "OPT_FAST=-O0 OPT_SLOW=-O0 OPT_GLOBAL=-O0" \
         +incdir+$(UVM_HOME)/src $(addprefix +incdir+,$(INC)) $(UVM_HOME)/src/uvm_pkg.sv $(SRC) $(UVM_HOME)/src/dpi/uvm_dpi.cc

compile_verilator:
	@mkdir -p $(OUT)
	$(VERILATOR) $(VFLAGS)

run_verilator: compile_verilator
	$(OUT)/obj/sim +UVM_TESTNAME=$(TEST_NAME) +verilator+seed+$(SEED)

clean:
	rm -rf $(OUT)
