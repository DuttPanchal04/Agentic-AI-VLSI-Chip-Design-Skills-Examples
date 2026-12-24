# Constraints Explanation — data_pipeline

This document explains each constraint in `data_pipeline.sdc`, why it is needed, and the underlying timing analysis implications.

---

## 1. Primary Clock Declaration

```tcl
create_clock -name clk -period 10.000 [get_ports clk]
```

**Why needed:**
- Declares the primary clock `clk` with a 10 ns period (100 MHz).
- This is the reference clock for all synchronous paths in the design.
- The default 50% duty cycle waveform `{0.000 5.000}` is appropriate for a standard system clock.
- All subsequent timing constraints (`set_input_delay`, `set_output_delay`, `set_clock_uncertainty`) reference this clock.

**Timing analysis impact:**
- STA uses this clock to compute launch/capture edges for setup and hold checks.
- Setup check: data launched at edge N must arrive before edge N+1 (minus setup time).
- Hold check: data launched at edge N must not arrive before edge N (plus hold time).

---

## 2. Clock Uncertainty

```tcl
set_clock_uncertainty -setup 0.200 [get_clocks clk]
set_clock_uncertainty -hold  0.200 [get_clocks clk]
```

**Why needed:**
- The timing requirements specify 0.2 ns clock uncertainty.
- Models jitter, clock skew, and margining that the tool cannot compute from the netlist alone (especially pre-CTS).
- Applied to both setup and hold analysis.

**Timing analysis impact:**
- **Setup**: Increases the required data arrival time by 0.2 ns (effectively reduces the clock period by 0.2 ns for setup analysis).
- **Hold**: Increases the required hold window by 0.2 ns (makes hold checks stricter).
- Without this, STA would be optimistic and could miss violations that appear in silicon.

---

## 3. Input Delays (`set_input_delay`)

```tcl
set_input_delay -clock clk -max 2.0 [get_ports {valid_in data_in[*]}]
set_input_delay -clock clk -min 0.5 [get_ports {valid_in data_in[*]}]
```

**Why needed:**
- Constrains the arrival time of external signals (`valid_in`, `data_in[7:0]`) relative to the clock `clk`.
- **`-max` (2.0 ns)**: Used for **setup analysis**. Represents the latest time data can arrive at the input port after the clock edge. This budget includes external device clock-to-output delay + board trace delay.
- **`-min` (0.5 ns)**: Used for **hold analysis**. Represents the earliest time data can arrive at the input port after the clock edge. This budget includes external device minimum clock-to-output delay − board trace skew.

**How input delays affect timing analysis:**
- **Setup path**: External device launches data at clock edge → data travels through board traces → arrives at FPGA/ASIC input port. STA checks: `T_clk_period ≥ T_ext_co_max + T_trace + T_input_delay_max + T_internal_comb + T_setup`. The `set_input_delay -max` provides the external portion of this budget.
- **Hold path**: External device launches data at clock edge → data must not change too quickly relative to the same clock edge at the receiver. STA checks: `T_ext_co_min + T_trace_min ≥ T_hold + T_input_delay_min`. The `set_input_delay -min` provides the external hold budget.

**Why both -max and -min are required:**
- Omitting `-min` leaves hold unconstrained at the I/O boundary — the tool will not flag hold violations on input paths.
- Omitting `-max` leaves setup unconstrained — the tool will not flag setup violations on input paths.

**Port grouping:**
- Both `valid_in` and `data_in[*]` share the same clock and timing budget per the requirements (all functional I/O is synchronous to clk with identical delays).

---

## 4. Output Delays (`set_output_delay`)

```tcl
set_output_delay -clock clk -max 2.0 [get_ports {valid_out data_out[*]}]
set_output_delay -clock clk -min 0.5 [get_ports {valid_out data_out[*]}]
```

**Why needed:**
- Constrains the required arrival time of outputs (`valid_out`, `data_out[7:0]`) at the external receiver relative to the clock `clk`.
- **`-max` (2.0 ns)**: Used for **setup analysis** at the receiver. Represents the time the external receiver needs (setup time + trace delay) relative to the clock edge.
- **`-min` (0.5 ns)**: Used for **hold analysis** at the receiver. Represents the hold requirement at the external receiver minus trace delay.

**How output delays affect timing analysis:**
- **Setup path**: FPGA/ASIC launches data at clock edge → data travels through internal logic + output buffer + board traces → arrives at external receiver. STA checks: `T_internal_comb + T_output_delay_max + T_trace + T_ext_setup ≤ T_clk_period`. The `set_output_delay -max` provides the external portion (receiver setup + trace).
- **Hold path**: FPGA/ASIC launches data at clock edge → data must not arrive too early at the receiver relative to the same clock edge. STA checks: `T_internal_comb_min + T_output_delay_min + T_trace_min ≥ T_ext_hold`. The `set_output_delay -min` provides the external hold budget.

**Note on positive -min:**
- A positive `-min` output delay (0.5 ns) means the external receiver has a hold requirement that data must be stable for 0.5 ns after the clock edge.
- A negative `-min` would indicate data leaves the chip before the reference clock edge (common when trace delay exceeds receiver hold time). The requirements specify 0.5 ns, so we use positive.

---

## 5. Port Electrical Constraints

### Input Transition
```tcl
set_input_transition 0.100 [get_ports {valid_in data_in[*]}]
```

**Why needed:**
- Specifies the slew rate (transition time) of signals arriving at input ports.
- Without this, the tool assumes an ideal (infinitely fast) driver, leading to optimistic internal timing.
- 0.1 ns models a typical external driver's output transition.

**Timing analysis impact:**
- Affects the delay through the input buffer and first stage of logic.
- Slower transition → more delay through input buffer → potentially worse setup slack but better hold slack.

### Output Load
```tcl
set_load 0.05 [get_ports {valid_out data_out[*]}]
```

**Why needed:**
- Specifies the capacitive load that output ports drive (external receiver input capacitance + PCB trace capacitance).
- Without this, the tool assumes zero load, leading to optimistic output timing.
- 0.05 pF is a typical small load for on-chip or short-trace interfaces.

**Timing analysis impact:**
- Affects the delay through the output buffer.
- Larger load → slower output transition → longer clock-to-output delay → worse setup slack but better hold slack.

---

## 6. Asynchronous Reset Handling

```tcl
set_false_path -from [get_ports rst_n]
```

**Why needed:**
- `rst_n` is an **asynchronous active-low reset** (per timing requirements and RTL: `always_ff @(posedge clk or negedge rst_n)`).
- The **assertion** edge of an async reset has no timing relationship to `clk` — it can occur at any time.
- STA cannot meaningfully analyze setup/hold on an asynchronous assertion path, so it would report spurious violations.

**What this does:**
- Removes all timing paths **from** the `rst_n` port from STA analysis.
- Suppresses violations on the async assertion path.

**What this does NOT do (and shouldn't):**
- Does not constrain the **deassertion** path. In the RTL, reset deassertion is synchronous (sampled on `negedge rst_n` in the always_ff block, but the flops capture on `posedge clk`). The synchronized reset path through the flops is covered by normal setup/hold analysis on the `clk` domain.
- Does not replace the need for a proper reset synchronizer in RTL (which this design has implicitly via the async reset in the sensitivity list).

**Alternative considered:**
- Could use `set_false_path -from [get_ports rst_n] -to [all_registers]` to be more precise, but `-from [get_ports rst_n]` is standard practice and covers all paths originating from the reset port.

---

## 7. Assumptions and Missing Information

| Item | Assumption / Status | Impact |
|------|---------------------|--------|
| **Clock duty cycle** | 50% (default) | If actual duty cycle differs, `create_clock -waveform` should be adjusted |
| **Generated clocks** | None (per requirements) | No `create_generated_clock` needed |
| **Multicycle paths** | None specified (per requirements) | No `set_multicycle_path` added |
| **False paths (other than reset)** | None specified | No additional `set_false_path` |
| **CDC paths** | Single clock domain only | No `set_clock_groups` or `set_max_delay -datapath_only` needed |
| **Voltage/Temp corners** | Not specified | Constraints are for typical corner; sign-off needs multi-corner SDC |
| **Parasitics** | Pre-layout (no RC extraction) | `set_load`/`set_input_transition` are estimates; post-layout needs back-annotation |
| **Clock latency** | Not specified (no source/network latency) | Only uncertainty applied; real flow adds `set_clock_latency` pre-CTS and `set_propagated_clock` post-CTS |
| **Driving cell model** | `set_input_transition` used instead of `set_driving_cell` | Simpler but less accurate; `set_driving_cell` preferred if library cell known |

---

## Summary of Constraints Applied

| Constraint | Purpose | Paths Covered |
|------------|---------|---------------|
| `create_clock` | Reference clock for all sync paths | All internal registers |
| `set_clock_uncertainty` | Jitter/skew/margin budget | All clk paths (setup + hold) |
| `set_input_delay -max` | External setup budget | `valid_in`, `data_in[7:0]` → internal flops |
| `set_input_delay -min` | External hold budget | `valid_in`, `data_in[7:0]` → internal flops |
| `set_output_delay -max` | Receiver setup budget | Internal flops → `valid_out`, `data_out[7:0]` |
| `set_output_delay -min` | Receiver hold budget | Internal flops → `valid_out`, `data_out[7:0]` |
| `set_input_transition` | Input slew model | `valid_in`, `data_in[7:0]` |
| `set_load` | Output capacitive load | `valid_out`, `data_out[7:0]` |
| `set_false_path` | Async reset assertion | `rst_n` → all registers |