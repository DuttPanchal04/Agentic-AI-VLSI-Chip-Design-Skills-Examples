# Constraints Review — data_pipeline.sdc

Review of the generated SDC against the **timing-constraints skill validation checklist** (from SKILL.md "Validation gates" and "Common failure modes").

---

## Validation Gate Results

| Gate | Check | Result | Notes |
|------|-------|--------|-------|
| **Gate 1** | `report_clocks` — zero clocks with unknown period or missing source | ✅ PASS | One clock `clk` declared with 10.000 ns period, source = port `clk` |
| **Gate 2** | `check_timing` / `report_io` — zero unconstrained I/O paths | ✅ PASS | All 4 functional I/O ports (valid_in, data_in[7:0], valid_out, data_out[7:0]) have both input_delay and output_delay with -max and -min. Reset port has false_path. |
| **Gate 3** | `report_clock_interaction` — all async pairs show "No Analysis" | ✅ N/A | Single clock domain; no clock groups needed |
| **Gate 4** | `report_exceptions` — every exception has documented rationale | ✅ PASS | One exception: `set_false_path -from [get_ports rst_n]` — rationale documented in SDC and explanation |
| **Gate 5** | CDC tool — zero unwaived CDC violations | ✅ N/A | Single clock domain; no CDC paths |
| **Gate 6** | `report_timing_summary` — WNS ≥ 0 on all path groups | ⚠️ CANNOT VERIFY | Requires synthesized netlist and STA run; SDC is structurally correct |

---

## Common Failure Mode Check

| Failure Mode | Check | Status |
|--------------|-------|--------|
| Setup violation on known-static register | Missing `set_false_path` | ✅ N/A — no static registers |
| Hold violation after multicycle setup | Missing `set_multicycle_path -hold` | ✅ N/A — no multicycle paths |
| CDC tool flags gray-pointer path | `set_false_path` used instead of `set_max_delay -datapath_only` | ✅ N/A — no CDC |
| `report_clocks` shows duplicate/spurious generated clocks | Auto-derived vs explicit conflict | ✅ N/A — no generated clocks |
| `CRITICAL WARNING: clock not reaching destination` | Clock on non-clock routing | ✅ N/A — generic ASIC, no FPGA routing |
| I/O unconstrained after `set_input_delay` | Port name glob mismatch | ✅ PASS — explicit port list `{valid_in data_in[*]}` matches RTL |
| All paths critical after `set_clock_groups` removed | Wrong group membership | ✅ N/A — no clock groups |

---

## Constraint Completeness Review

### Required Constraints (per skill Procedure §1–6)

| Step | Requirement | Implemented? | Notes |
|------|-------------|--------------|-------|
| 1 | Declare primary clocks (`create_clock`) | ✅ YES | `create_clock -name clk -period 10.000 [get_ports clk]` |
| 2 | Declare generated clocks | ✅ N/A | Requirements state: "No generated clocks exist" |
| 3 | Set clock groups (async/exclusive) | ✅ N/A | Single clock domain |
| 4 | Apply I/O delays (`set_input_delay`, `set_output_delay`) | ✅ YES | Both -max and -min for all functional I/O |
| 5 | Add path exceptions (false path, multicycle) | ✅ YES | `set_false_path` for async reset only |
| 6 | Constrain CDC max-delay paths | ✅ N/A | No CDC |
| 7 | Apply Xilinx XDC properties | ✅ N/A | Target: Generic ASIC |

### Electrical Constraints (per `port-electrical-constraints.md`)

| Constraint | Implemented? | Notes |
|------------|--------------|-------|
| Input driver model (`set_driving_cell` or `set_input_transition`) | ✅ YES | `set_input_transition 0.100` on all inputs |
| Output load (`set_load`, `set_fanout_load`, or `set_port_fanout_number`) | ✅ YES | `set_load 0.05` on all outputs |
| Clock transition (`set_clock_transition` pre-CTS / `set_input_transition` post-CTS) | ⚠️ PARTIAL | Not applied — clock port `clk` has no transition/load constraint. For pre-CTS generic ASIC, `set_clock_transition` on `clk` would be appropriate. |

---

## Issues Identified

### 1. Missing Clock Port Electrical Constraints ⚠️

**Issue:** The clock input port `clk` has no `set_input_transition` or `set_driving_cell` constraint.

**Impact:** STA assumes ideal (zero) transition on the clock port, which underestimates clock latency and can mask setup/hold violations.

**Fix:** Add one of:
```tcl
# Option A: Direct transition (simple)
set_input_transition 0.100 [get_ports clk]

# Option B: Driving cell model (preferred if library known)
set_driving_cell -lib_cell BUFX2 [get_ports clk]
```

**Note:** The requirements specify "Input transition: 0.1 ns" under ELECTRICAL CONSTRAINTS. This applies to all inputs including the clock.

---

### 2. Clock Uncertainty Applied to Both Setup and Hold ⚠️

**Issue:** `set_clock_uncertainty 0.200` applied to both `-setup` and `-hold`.

**Assessment:** The requirements state "Clock uncertainty: 0.2 ns" without distinguishing setup vs hold. In practice:
- Setup uncertainty typically larger (jitter + skew + margin)
- Hold uncertainty typically smaller (skew + margin only, no jitter)

**Recommendation:** If this is a pre-CTS constraint, 0.2 ns for both is a reasonable conservative estimate. For sign-off, separate values would be better (e.g., setup 0.25 ns, hold 0.1 ns).

---

### 3. Output Delay -min Value Positive (0.5 ns) ⚠️

**Issue:** `set_output_delay -min 0.5` — positive hold budget.

**Assessment:** In many system-synchronous interfaces, the output hold budget is negative (data must leave before clock edge due to trace delay > receiver hold). However, the requirements explicitly specify "Minimum output delay: 0.5 ns", so this correctly reflects the given specification.

**Recommendation:** Verify with board-level signal integrity analysis. If the actual receiver hold + trace delay yields a negative budget, update to negative value.

---

### 4. No `set_disable_timing` for Combinational Feedthrough ⚠️

**Issue:** The design has a direct combinational path from `data_in` to `data_out` when `valid_in` is high (see RTL: `if (valid_in) data_out <= data_in;`).

**Assessment:** This is a registered path (data_out is a flop output), not a combinational feedthrough. The path is: `data_in` → flop (data_out) → output port. No `set_disable_timing` needed.

---

### 5. Port Glob Pattern `{valid_in data_in[*]}` vs Individual Ports

**Assessment:** The SDC uses `[get_ports {valid_in data_in[*]})]` which expands to `valid_in` and `data_in[0]` through `data_in[7]`. This matches the RTL exactly. Alternative would be to list each port individually, but the glob is correct and maintainable.

---

## Unnecessary / Missing Constraints

### Correctly OMITTED (per requirements "No multicycle or false-path exceptions are specified")

| Constraint | Reason Omitted |
|------------|----------------|
| `set_multicycle_path` | No slow data paths specified |
| `set_false_path` (other than reset) | No static/config registers specified |
| `set_max_delay -datapath_only` | No CDC paths |
| `set_clock_groups` | Single clock domain |
| `create_generated_clock` | No PLL/MMCM or clock dividers |

### NOT APPLICABLE (Target: Generic ASIC)

| Constraint | Reason |
|------------|--------|
| `set_property PACKAGE_PIN` | FPGA only |
| `set_property IOSTANDARD` | FPGA only |
| `set_property CLOCK_DEDICATED_ROUTE` | FPGA only |
| `create_pblock`, `PROHIBIT` | FPGA floorplanning only |

---

## Recommendations for Production Use

1. **Add clock port transition constraint** (see Issue #1 above)
2. **Separate setup/hold uncertainty** if moving to sign-off
3. **Add `set_clock_latency -source`** for off-chip clock path (board trace + package delay)
4. **Add `set_clock_latency` (network)** as pre-CTS estimate
5. **Switch to `set_propagated_clock`** post-CTS
6. **Verify with `check_timing`** after synthesis:
   ```tcl
   check_timing -include {no_driving_cell no_input_delay no_output_delay no_load no_clock}
   ```
7. **Run multi-corner STA** (SS, FF, TT corners) for sign-off

---

## Summary

| Category | Status |
|----------|--------|
| **Clock declaration** | ✅ Complete |
| **Clock uncertainty** | ✅ Complete (conservative) |
| **I/O delays** | ✅ Complete (all ports, both -max/-min) |
| **Electrical constraints (data ports)** | ✅ Complete |
| **Electrical constraints (clock port)** | ⚠️ **Missing** — add `set_input_transition` on `clk` |
| **Reset handling** | ✅ Complete (async assertion false-pathed) |
| **CDC constraints** | ✅ N/A |
| **Multicycle/false path** | ✅ N/A |
| **FPGA-specific** | ✅ N/A |

**Overall:** The SDC is **functionally complete** for the given requirements and correctly implements all specified constraints. The only actionable gap is the missing clock port transition constraint (Issue #1), which should be added before running STA.