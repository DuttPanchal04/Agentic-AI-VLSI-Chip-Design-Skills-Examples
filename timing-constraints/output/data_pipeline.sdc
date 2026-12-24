# data_pipeline.sdc — Timing Constraints for data_pipeline
#
# Design: data_pipeline
# Target: Generic ASIC
# Standard: SDC 1.9
#
# Generated per timing_requirements.md and timing-constraints skill
#
# ─────────────────────────────────────────────────────────────────────────────
# SECTION 1: Primary clock declaration
# ─────────────────────────────────────────────────────────────────────────────
# Clock port: clk
# Period: 10.000 ns (100 MHz)
# Duty cycle: 50% (default waveform {0.000 5.000})
create_clock -name clk -period 10.000 [get_ports clk]

# ─────────────────────────────────────────────────────────────────────────────
# SECTION 2: Clock uncertainty
# ─────────────────────────────────────────────────────────────────────────────
# Clock uncertainty: 0.2 ns (setup and hold)
# This models jitter, skew, and margin that STA cannot compute
# Pre-CTS: apply to both setup and hold
set_clock_uncertainty -setup 0.200 [get_clocks clk]
set_clock_uncertainty -hold  0.200 [get_clocks clk]

# ─────────────────────────────────────────────────────────────────────────────
# SECTION 3: I/O delays — system-synchronous
# ─────────────────────────────────────────────────────────────────────────────
# All functional I/O is synchronous to clk (per timing_requirements.md)
# Input delay budget:
#   -max (setup) = 2.0 ns  — latest data arrival relative to clock edge
#   -min (hold)  = 0.5 ns  — earliest data arrival relative to clock edge
set_input_delay -clock clk -max 2.0 [get_ports {valid_in data_in[*]}]
set_input_delay -clock clk -min 0.5 [get_ports {valid_in data_in[*]}]

# Output delay budget:
#   -max (setup) = 2.0 ns  — time receiver needs relative to clock edge
#   -min (hold)  = 0.5 ns  — hold requirement at receiver
# Negative -min would indicate data leaves before clock edge, but here
# we use positive 0.5 ns per the requirements
set_output_delay -clock clk -max 2.0 [get_ports {valid_out data_out[*]}]
set_output_delay -clock clk -min 0.5 [get_ports {valid_out data_out[*]}]

# ─────────────────────────────────────────────────────────────────────────────
# SECTION 4: Port electrical constraints
# ─────────────────────────────────────────────────────────────────────────────
# Input transition: 0.1 ns (slew rate at input ports)
# Models the external driver's transition time
set_input_transition 0.100 [get_ports {valid_in data_in[*]}]

# Output load: 0.05 pF (capacitive load at output ports)
# Models the external receiver's input capacitance + trace capacitance
set_load 0.05 [get_ports {valid_out data_out[*]}]

# ─────────────────────────────────────────────────────────────────────────────
# SECTION 5: Asynchronous reset handling
# ─────────────────────────────────────────────────────────────────────────────
# rst_n is an asynchronous active-low reset (per timing_requirements.md)
# Assertion edge has no timing relationship to clk — false path suppresses
# spurious setup/hold violations on the async assertion path.
# Deassertion is synchronous in RTL (negedge rst_n in always_ff) and will
# be covered by normal setup/hold analysis on the synchronized reset path.
set_false_path -from [get_ports rst_n]

# ─────────────────────────────────────────────────────────────────────────────
# SECTION 6: Verification commands (for reference)
# ─────────────────────────────────────────────────────────────────────────────
# Run these to validate constraints:
#   report_clocks
#   check_timing -include {no_driving_cell no_input_delay no_output_delay no_load}
#   report_timing -from [get_ports {valid_in data_in[*]}] -to [get_ports {valid_out data_out[*]}]
#   report_timing -from [get_ports rst_n]
#   report_exceptions