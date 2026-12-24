tier := build-sim

SRCS := cdc_synchronizer.sv tb_cdc_synchronizer.sv

TOP  := tb_cdc_synchronizer

REPO_ROOT ?= $(abspath $(CURDIR)/../../../..)

include $(REPO_ROOT)/tools.mk

.PHONY: verify clean synth waves

verify: $(SIM_VERIFY_TARGET)

clean:
	$(SIM_CLEAN)
	rm -f *.vcd *.fst

# Synthesis with Yosys (generic technology mapping)
synth:
	yosys -p "read_verilog -sv cdc_synchronizer.sv; synth -top cdc_synchronizer; stat"

# Synthesis with Yosys and show schematic
synth-show:
	yosys -p "read_verilog -sv cdc_synchronizer.sv; synth -top cdc_synchronizer; show"

# Run simulation with VCD dump for gtkwave
waves:
	iverilog -g2012 -Wall -DVCD_DUMP -o sim.out cdc_synchronizer.sv tb_cdc_synchronizer.sv
	vvp sim.out
	@echo "VCD written to dump.vcd — open with: gtkwave dump.vcd"

# Quick compile check (no simulation)
compile-check:
	iverilog -g2012 -Wall -tnull -s $(TOP) $(SRCS)
	@echo "Compile check passed"

# Lint with Verilator (if available)
lint:
	@which verilator > /dev/null 2>&1 && verilator --lint-only -Wall -Wno-UNUSED -Wno-UNOPTFLAT --top-module $(TOP) $(SRCS) || echo "Verilator not installed, skipping lint"