# Power Analysis: Operand Isolation on 8×8 Multiplier

## Original RTL Behavior (`input/multiplier.v`)

```systemverilog
assign product = a * b;

always @(posedge clk) begin
    if (enable)
        result <= product;
end
```

### Switching Activity Analysis

| Signal | Activity When `enable = 0` | Activity When `enable = 1` |
|--------|---------------------------|---------------------------|
| `a`, `b` inputs | Toggle freely (driven by upstream logic) | Toggle freely |
| `product` (combinational multiplier output) | **Toggles on every `a`/`b` change** — full 16-bit multiplier switching | Toggles on every `a`/`b` change |
| `result` (registered output) | **Holds value** (clock enable prevents update) | Updates every cycle |

**Key observation**: The combinational multiplier `a * b` is **always active**. Even when `enable = 0` and the result is not captured, the multiplier's internal carry-save array / Booth encoder / Wallace tree continues to switch every time `a` or `b` changes. This wastes dynamic power:

```
P_dynamic ∝ α × C × V² × f
```

Where `α` (activity factor) of the multiplier's internal nodes remains high regardless of `enable`.

---

## Optimized RTL Behavior (`output/multiplier_optimized.v`)

```systemverilog
wire [7:0] isolated_a = enable ? a : 8'b0;
wire [7:0] isolated_b = enable ? b : 8'b0;
assign product = isolated_a * isolated_b;
```

### Switching Activity Analysis

| Signal | Activity When `enable = 0` | Activity When `enable = 1` |
|--------|---------------------------|---------------------------|
| `a`, `b` inputs | Toggle freely (upstream unchanged) | Toggle freely |
| `isolated_a`, `isolated_b` | **Constant 0** — no transitions | Follow `a`, `b` |
| `product` (combinational multiplier output) | **Constant 0** — multiplier sees `0 × 0` | Toggles on `a`/`b` changes |
| `result` (registered output) | Holds value | Updates every cycle |

**Key improvement**: When `enable = 0`, the multiplier inputs are tied to zero. The entire combinational multiplier network sees static inputs → **zero switching activity** inside the multiplier.

---

## Power-Saving Principle: Operand Isolation

### Dynamic Power Equation Context

```
P_dynamic = α × C × V² × f
```

Operand isolation **reduces `α` (activity factor)** of the arithmetic unit's internal capacitance `C` by preventing input transitions from propagating into the computation when the result is not needed.

### Why It Works on Multipliers

Multipliers have **high internal capacitance** and **high switching activity**:
- 8×8 array multiplier: ~64 partial product AND gates + multi-layer adder tree
- Booth-encoded: fewer partial products but complex recoding logic
- Wallace/Dadda trees: multiple reduction layers with high fanout

Each input transition propagates through **multiple logic levels**, toggling many internal nodes. Gating inputs at the boundary eliminates *all* downstream switching.

### Comparison: Two Coding Styles

| Style | Code | Multiplier Inputs When `enable=0` |
|-------|------|-----------------------------------|
| ❌ No isolation | `assign product = a * b;` | `a`, `b` (live, toggling) |
| ✅ Operand isolation | `assign isolated_a = enable ? a : 8'b0;`<br>`assign isolated_b = enable ? b : 8'b0;`<br>`assign product = isolated_a * isolated_b;` | `0`, `0` (static) |

**Both are functionally equivalent** when `enable=1`. The difference is **only in activity factor during `enable=0` cycles**.

---

## Limitations & Caveats

### 1. No Measured Power Savings Claimed

**Actual power improvement requires activity-based power analysis** (e.g., PrimeTime PX with SAIF/FSDB/VCD from realistic stimulus). RTL-level analysis cannot quantify savings because:

| Factor | Why RTL Cannot Capture It |
|--------|---------------------------|
| Clock tree power | Depends on placement, CTS, buffer insertion |
| Routing capacitance | Post-place-and-route extraction needed |
| Glitch power | Requires gate-level timing simulation |
| Upstream logic activity | `a`/`b` toggle rates depend on system workload |
| Synthesis optimization | Tool may restructure multiplier (Booth vs array) |

### 2. Isolation Logic Overhead

The isolation muxes (`enable ? a : 0`) add:
- 2 × 8-bit 2:1 muxes = 16 LUTs (FPGA) or ~16 gates (ASIC)
- Negligible compared to multiplier (~500+ gates), but non-zero

### 3. Timing Impact

- **Original**: `a`/`b` → multiplier → `result` (register)
- **Optimized**: `a`/`b` → isolation mux → multiplier → `result` (register)

The isolation mux adds **one logic level** on the critical path. For high-frequency designs, this may require:
- Retiming (move mux after register if possible)
- Pipeline the multiplier
- Accept the delay if slack permits

### 4. Only Reduces Multiplier Internal Switching

Does **not** reduce:
- Upstream logic driving `a`/`b` (still toggles)
- Clock tree power (clock still toggles the `result` register)
- Register `result` clock-input capacitance

### 5. Anti-Pattern Warning (from skill)

> **Anti-pattern #4**: "Operand isolation that gates control signals. Only data inputs to wide arithmetic should be isolated; gating control causes deadlocks."

Here we correctly gate **only data operands** (`a`, `b`), not the `enable` control itself.

---

## When Operand Isolation Is Most Effective

| Scenario | Expected Benefit |
|----------|------------------|
| Multiplier idle > 50% cycles | High (α reduced proportionally) |
| Wide multipliers (16×16, 32×32, DSP blocks) | Very high (C is large) |
| Always-on clock domain, sporadic compute | High |
| Already clock-gated at register level | Complementary (clock gating saves register/clock power; operand isolation saves combinational power) |

---

## Summary

| Aspect | Original | Optimized |
|--------|----------|-----------|
| Multiplier activity when `enable=0` | Full switching | Zero switching |
| Added hardware | None | 2× 8-bit muxes |
| Critical path delay | Baseline | +1 mux level |
| Power analysis needed | Yes | Yes (to quantify) |
| Functional equivalence | ✓ | ✓ (when `enable=1`) |

**Bottom line**: Operand isolation is a **correct-by-construction RTL transform** that reduces activity factor of wide arithmetic units. It is synthesizable, technology-independent, and verifiable by formal equivalence checking. Actual wattage savings require post-synthesis/post-P&R power analysis with realistic activity data.