#!/usr/bin/env quartus_sh -t

# Quartus Tcl Script for led_counter project
# Target Device: 5CSEMA5F31C6 (Cyclone V)
# Top-level Entity: led_counter
# Input RTL: ../input/led_counter.v

# Load required Quartus packages
package require ::quartus::project
package require ::quartus::flow
package require ::quartus::report

# Project configuration
set PROJECT_NAME "led_counter"
set TOP_ENTITY "led_counter"
set DEVICE "5CSEMA5F31C6"
set RTL_FILE "../input/led_counter.v"
set REPORT_DIR "reports"

# Create the project (overwrite if exists)
project_new $PROJECT_NAME -overwrite -family "Cyclone V"

# Assign target device
set_global_assignment -name DEVICE $DEVICE

# Assign top-level entity
set_global_assignment -name TOP_LEVEL_ENTITY $TOP_ENTITY

# Add the Verilog source file
set_global_assignment -name VERILOG_FILE $RTL_FILE

# Optional: Set project to use Verilog 2001 standard
set_global_assignment -name VERILOG_INPUT_VERSION VERILOG_2001

# Optional: Enable register retiming for optimization
set_global_assignment -name ADV_NETLIST_OPT_ALLOWED "ON"

# Run the full compilation flow
execute_flow -compile

# Extract compilation reports
load_report

# Resource utilization report
write_report_panel -file "$REPORT_DIR/utilization.rpt" "Fitter||Resource Section"
write_report_panel -file "$REPORT_DIR/summary.rpt" "Fitter||Summary"

# Timing analysis report
write_report_panel -file "$REPORT_DIR/timing.rpt" "Timing Analyzer||*"

# Synthesis report
write_report_panel -file "$REPORT_DIR/synthesis.rpt" "Analysis & Synthesis||*"

# Close the project properly
project_close

puts "Quartus compilation flow completed for $PROJECT_NAME"
puts "Reports available in: $REPORT_DIR/"