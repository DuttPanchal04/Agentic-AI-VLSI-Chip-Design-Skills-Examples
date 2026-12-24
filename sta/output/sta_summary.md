# STA Timing Summary — simple_datapath

## Overall Timing Status

| Metric | Value | Status |
|--------|-------|--------|
| **Clock Period** | 5.000 ns (200 MHz) | — |
| **WNS (Setup)** | **-0.420 ns** | ❌ **FAIL** |
| **WHS (Hold)** | **-0.100 ns** | ❌ **FAIL** |
| **TNS (Setup)** | -0.420 ns (1 path) | ❌ |
| **TNS (Hold)** | -0.100 ns (1 path) | ❌ |

**Verdict**: **Design does NOT meet timing** — both setup and hold violations exist.

---

## Problems Ranked by Priority

| Priority | Path | Violation | Slack | Impact | Why First? |
|----------|------|-----------|-------|--------|------------|
| **1** | `u_reg_a` → `u_reg_b` | **Setup** | -0.420 ns | **WNS** — limits max frequency | Setup violations cap clock frequency; fixing this may also help hold budget |
| **2** | `u_reg_c` → `u_reg_d` | **Hold** | -0.100 ns | Silicon failure risk | Hold failures cause metastability on silicon; easier to fix (add buffers) |
| 3 | `u_reg_e` → `u_reg_f` | Setup (pass) | +1.900 ns | **Resource** — 1.9 ns slack available | Can donate skew to help Priority 1 |

---

## Fix Investigation Order

### 🥇 First: Setup Violation (Path 1) — `-0.420 ns`

**Investigate in this order:**

1. **Sanity-check the constraint** (5 min)
   - Is `create_clock -period 5.0` correct for `core_clk`?
   - Should this path be `set_multicycle_path`? (e.g., control path updated every 2 cycles)
   - Is `set_clock_uncertainty 0.200` realistic post-CTS? (Pre-CTS typical: 200–400 ps)

2. **Check for CRPR & derate** (5 min)
   - Run `report_timing -path_type full_clock_expanded -derate`
   - If CRPR missing → enable it (recovers 10–30 ps)
   - If derate = 1.000 at 28nm+ → load AOCV tables

3. **Assess useful skew budget** (10 min)
   - Path 3 has **+1.900 ns slack** → can lend ~0.3 ns to Path 1
   - Apply `set_clock_latency -late 0.300 [get_pins u_reg_b/CK]`
   - Verify Path 3 still has >0.5 ns margin after

4. **Logic optimization** (hours–days)
   - `report_timing -through u_reg_a/Q -path_type full` → identify slowest cells
   - Retiming: `synth -retime` or manual pipeline register insertion
   - If 4.7 ns is one monstrous LUT chain → factor/rewrite RTL

### 🥈 Second: Hold Violation (Path 2) — `-0.100 ns`

**Investigate in this order:**

1. **Let CTS fix it** (automatic)
   - Run CTS with `set_propagated_clock` — tool inserts hold buffers
   - Post-CTS: `report_clock_skew` should show skew ≤ hold uncertainty

2. **If CTS fails** (manual)
   - Add 1–2 `BUF_X1` cells on `u_reg_c/Q` → `u_reg_d/D` path
   - Target: increase min delay from 0.080 ns → >0.180 ns
   - Re-run `report_timing -delay_type min`

3. **Verify no setup regression**
   - Hold buffers add max delay too — re-check Path 1 slack

### 🥉 Third: Leverage Slack (Path 3)

- **Only after** Paths 1 & 2 are stable
- Path 3's +1.9 ns is a **skew budget resource**, not a problem
- Use `set_clock_latency` to shift capture clock later (helps setup, hurts hold)
- **Must** verify Path 2 doesn't degrade beyond -0.100 ns

---

## Quick Reference: Setup vs Hold Fixes

| | **Setup Fix** | **Hold Fix** |
|---|---|---|
| **Goal** | Make data **arrive earlier** | Make data **arrive later** |
| **Knob** | Reduce `T_logic`, `T_cq` | Increase `T_logic`, `T_cq` |
| **RTL** | Pipeline, restructure, factor | Rarely RTL — usually buffers |
| **Physical** | Upsize cells, improve placement | Insert delay buffers |
| **Clock** | Useful skew (borrow from next) | Reduce skew, balance tree |
| **Constraint** | Multicycle (if valid) | Multicycle `-hold` companion |

---

## Sign-off Checklist (Per STA Skill Gates)

| Gate | Check | Status |
|------|-------|--------|
| **Gate 1** | `check_timing` — no unconstrained endpoints | ⬜ Verify |
| **Gate 2** | `report_clocks` — all clocks have period/source | ⬜ Verify |
| **Gate 3** | `report_timing_summary` — WNS ≥ 0, WHS ≥ 0 **all corners** | ❌ **FAIL** |
| **Gate 4** | `report_min_pulse_width`, `report_clock_skew` clean | ⬜ Verify |
| **Gate 5** | SI-enabled — delta-delays within noise budget | ⬜ Verify |
| **Gate 6** | OCV/AOCV/POCV matches foundry deck | ⬜ Verify |

---

## Bottom Line

> **Fix setup first** (frequency limiter), **then hold** (silicon killer). Path 3's slack is your currency — spend it wisely via useful skew. Always re-run full MMMC sign-off after each fix.

> **Disclaimer**: Based on illustrative report only. No actual STA sign-off performed.