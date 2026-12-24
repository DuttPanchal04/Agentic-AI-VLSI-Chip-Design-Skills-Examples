# Vivado Non-Project Mode Synthesis Flow
# Target: xc7a35tcpg236-1 (Artix-7)
# Top module: led_counter
# RTL source: ../input/led_counter.v

#===============================================================================
# Setup: Resolve absolute paths (works with WSL→Windows path conversion)
#===============================================================================
set script_dir      [file dirname [info script]]
set rtl_file        [file join $script_dir "../input/led_counter.v"]
set top_module      "led_counter"
set part            "xc7a35tcpg236-1"
set synth_dcp       [file join $script_dir "led_counter_synth.dcp"]
set util_report     [file join $script_dir "utilization_report.rpt"]

#===============================================================================
# Step 1: Read RTL sources
#===============================================================================
# read_verilog parses the Verilog/SystemVerilog file and elaborates the design
# hierarchy. In non-project mode, this builds the in-memory design database.
puts "INFO: Reading RTL source: $rtl_file"
read_verilog $rtl_file

#===============================================================================
# Step 2: Set top module (explicit, though read_verilog often infers it)
#===============================================================================
# Explicitly declare the top module to avoid ambiguity if multiple modules exist.
set_property top $top_module [current_fileset]

#===============================================================================
# Step 3: Run synthesis for target FPGA part
#===============================================================================
# synth_design performs logic synthesis: elaboration, optimization, technology
# mapping to the target device primitives (LUTs, FFs, BRAM, DSP, IOBs).
# -top specifies the instance to synthesize as the top level.
# -part selects the target device (Artix-7 xc7a35tcpg236-1, speed grade -1).
puts "INFO: Running synthesis for part: $part"
synth_design -top $top_module -part $part

#===============================================================================
# Step 4: Generate utilization report
#===============================================================================
# report_utilization summarizes resource usage (LUTs, FFs, BRAM, DSP, IOB, etc.)
# after synthesis. The -file switch writes a human-readable text report to disk.
# This is the primary artifact for checking resource fit.
puts "INFO: Generating utilization report: $util_report"
report_utilization -file $util_report

#===============================================================================
# Step 5: Save synthesized design checkpoint
#===============================================================================
# write_checkpoint saves the full in-memory design database (netlist + constraints
# + properties) to a .dcp file. This checkpoint can be reloaded later for
# implementation (opt_design, place_design, route_design) without re-synthesis.
puts "INFO: Writing synthesis checkpoint: $synth_dcp"
write_checkpoint -force $synth_dcp

puts "INFO: Synthesis flow completed successfully."