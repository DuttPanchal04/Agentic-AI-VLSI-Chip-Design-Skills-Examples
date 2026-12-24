# STA Timing Report Analysis

## Design Information
- **Design**: `simple_datapath`
- **Clock**: `core_clk`
- **Clock Period**: 5.000 ns (200 MHz)

---

## Path 1: Setup Violation (Critical)

| Field | Value |
|-------|-------|
| **Startpoint** | `u_reg_a/Q` (launch register output) |
| **Endpoint** | `u_reg_b/D` (capture register input) |
| **Data Arrival Time** | 5.420 ns |
| **Data Required Time** | 5.000 ns |
| **Setup Slack** | **-0.420 ns** ❌ |

### Path Delay Breakdown
| Component | Delay | Equation Term |
|-----------|-------|---------------|
| Clock-to-Q Delay | 0.350 ns | `T_cq` |
| Combinational Logic Delay | 4.700 ns | `T_logic` |
| Setup Time (capture flop) | 0.250 ns | `T_setup` |
| Clock Uncertainty | 0.200 ns | `T_uncertainty` |

### Slack Calculation (Setup)
```
Setup Slack = Data Required Time - Data Arrival Time
            = 5.000 ns - 5.420 ns
            = -0.420 ns  ← VIOLATION
```

**Equation view:**
```
Data Arrival  = T_launch_clk + T_cq + T_logic
Data Required = T_capture_clk + T_period - T_setup - T_uncertainty + T_CRPR_credit

Slack = (T_capture_clk + T_period - T_setup - T_uncertainty)
        - (T_launch_clk + T_cq + T_logic) + T_CRPR_credit
```

**Why this fails:**
- The combinational path (4.700 ns) + clock-to-Q (0.350 ns) = 5.050 ns already exceeds the 5.000 ns period
- Adding setup time (0.250 ns) and uncertainty (0.200 ns) pushes required arrival to 5.420 ns
- **The logic is simply too slow for a 5 ns period** — this is a real timing closure problem, not a constraint bug

### Diagnosis
- **Path Group**: reg → reg (internal datapath)
- **Violation Type**: Setup (max delay check)
- **Severity**: **Critical** — Worst Negative Slack (WNS) = -0.420 ns
- **Root Cause**: Excessive combinational delay (4.7 ns) for the given clock period

---

## Path 2: Hold Violation

| Field | Value |
|-------|-------|
| **Startpoint** | `u_reg_c/Q` |
| **Endpoint** | `u_reg_d/D` |
| **Data Arrival Time** | 0.080 ns |
| **Data Required Time** | 0.180 ns |
| **Hold Slack** | **-0.100 ns** ❌ |

### Path Delay Breakdown
| Component | Delay | Equation Term |
|-----------|-------|---------------|
| Clock-to-Q Delay (min) | 0.050 ns | `T_cq_min` |
| Combinational Delay (min) | 0.030 ns | `T_logic_min` |
| Hold Requirement | 0.080 ns | `T_hold` |
| Clock Skew Contribution | 0.020 ns | `T_skew = T_capture - T_launch` |

### Slack Calculation (Hold)
```
Hold Slack = Data Arrival Time - Data Required Time
           = 0.080 ns - 0.180 ns
           = -0.100 ns  ← VIOLATION
```

**Equation view (same-edge check):**
```
Data Arrival  = T_launch_clk + T_cq_min + T_logic_min
Data Required = T_capture_clk + T_hold + T_uncertainty

Slack = (T_launch_clk + T_cq_min + T_logic_min)
        - (T_capture_clk + T_hold + T_uncertainty) + T_CRPR_credit
```

**Why this fails:**
- Data arrives at 0.080 ns (very fast path: 0.050 + 0.030 ns)
- But capture clock arrives 0.020 ns **later** than launch clock (positive skew)
- Hold requirement (0.080 ns) + skew (0.020 ns) + uncertainty = 0.180 ns required
- **Fast logic + late capture clock = hold race**

### Diagnosis
- **Path Group**: reg → reg (internal datapath)
- **Violation Type**: Hold (min delay check)
- **Severity**: **High** — Negative hold slack means silicon failure risk
- **Root Cause**: Positive clock skew (capture later than launch) combined with minimal logic delay

> **Key Insight**: Setup and hold violations often coexist. Path 1 has *too much* logic delay; Path 2 has *too little*. This is typical — different paths in the same design face opposite problems.

---

## Path 3: Passing Setup Path (Healthy)

| Field | Value |
|-------|-------|
| **Startpoint** | `u_reg_e/Q` |
| **Endpoint** | `u_reg_f/D` |
| **Data Arrival Time** | 3.100 ns |
| **Data Required Time** | 5.000 ns |
| **Setup Slack** | **+1.900 ns** ✅ |

### Analysis
- **Margin**: 1.9 ns (38% of clock period)
- **Status**: Comfortable pass — no action needed
- **Use Case**: This path could absorb useful skew if needed to help Path 1

---

## Critical Path Identification

| Rank | Path | Slack | Type | Priority |
|------|------|-------|------|----------|
| **1** | Path 1 (`u_reg_a` → `u_reg_b`) | **-0.420 ns** | Setup | **CRITICAL** — WNS |
| **2** | Path 2 (`u_reg_c` → `u_reg_d`) | **-0.100 ns** | Hold | **HIGH** — WHS |
| 3 | Path 3 (`u_reg_e` → `u_reg_f`) | +1.900 ns | Setup | PASS |

**Worst Negative Slack (WNS)**: -0.420 ns (Path 1, Setup)
**Worst Hold Slack (WHS)**: -0.100 ns (Path 2, Hold)

---

## Recommended Corrective Actions

### For Path 1 (Setup Violation) — Priority 1

| Fix Tier | Action | Effort | Risk |
|----------|--------|--------|------|
| **1. Constraint Audit** | Verify `create_clock -period 5.0` is correct; check if this path should be multicycle | Low | None |
| **2. Useful Skew** | If Path 3 has 1.9 ns slack, borrow ~0.3 ns via `set_clock_latency` on capture flop | Medium | Must verify downstream |
| **3. Logic Restructure** | Factor combinational logic; break 4.7 ns path into 2–3 stages (retiming) | Medium | RTL change |
| **4. Pipelining** | Insert pipeline register in the 4.7 ns combinational chain | High | Latency +1 cycle |
| **5. Cell Upsizing** | Synthesize with larger drive cells on critical path | Low | Area/power increase |

> **First Step**: Run the sanity checklist from `setup-hold-equations.md` — verify period, uncertainty, library corner, and CRPR before touching RTL.

### For Path 2 (Hold Violation) — Priority 2

| Fix Tier | Action | Effort | Risk |
|----------|--------|--------|------|
| **1. CTS Hold Buffers** | Let CTS engine insert hold buffers (delay cells) on this path | Auto | Standard flow |
| **2. Reduce Skew** | Balance clock tree — reduce capture-clock lateness | Medium | May worsen setup elsewhere |
| **3. Add Delay** | Manually insert buffer on data path if CTS fails | Low | Area increase |

> **Hold fixes are usually easier** — they add delay (buffers), never remove logic. CTS tools handle this automatically post-placement.

### Cross-Cutting Checks

1. **MMMC Sign-off**: Verify setup at **slow-slow** corner, hold at **fast-fast** corner
2. **OCV/AOCV**: At 28nm+, flat OCV is insufficient — use AOCV/POCV per foundry deck
3. **CRPR**: Ensure `report_timing` shows CRPR credit; if missing, slack is pessimistic
4. **SI Crosstalk**: Enable SI-aware STA; delta-delays on clock net could worsen both violations

---

## Beginner-Friendly Summary

| Concept | Path 1 (Setup) | Path 2 (Hold) |
|---------|----------------|---------------|
| **Question** | "Does data arrive **in time** for the **next** clock edge?" | "Does data stay stable **long enough** after **this** clock edge?" |
| **Clock Edges** | Launch @ T=0, Capture @ T=5 ns | Both @ T=0 (same edge) |
| **Slack Formula** | Required (5 ns) - Arrival | Arrival - Required |
| **Positive Slack** | Data arrives early ✅ | Data arrives late enough ✅ |
| **Negative Slack** | Data late ❌ (too slow) | Data too early ❌ (too fast) |
| **Skew Effect** | Positive skew **helps** | Positive skew **hurts** |
| **Fix Direction** | **Reduce** delay (pipeline, restructure) | **Add** delay (buffers) |

---

> **Disclaimer**: This analysis is based on an illustrative timing report. No actual STA was run, and the design has not passed sign-off. Treat findings as educational examples for learning STA methodology.