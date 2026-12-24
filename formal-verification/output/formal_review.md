# Formal Verification Review

Review of `handshake_assertions.sv` against the skill's validation checklist.

---

## Validation Checklist Assessment

| Checklist Item | Status | Notes |
|----------------|--------|-------|
| Every concurrent property has `disable iff (!rst_n)` | ✅ PASS | All 12 properties (2 assume, 5 assert, 5 cover) use it |
| Inputs constrained with `assume`; outputs proven with `assert` | ✅ PASS | Reset and ready behavior assumed; protocol requirements asserted |
| Every `assert` has a paired `cover` showing precondition fires | ✅ PASS | Each assertion has at least one relevant cover property |
| No properties depend on un-modeled external state | ✅ PASS | Only uses clk, rst_n, valid, ready, data (all in interface) |
| Bound depth set explicitly; tool reports proven (not bounded-only) | ⚠️ PARTIAL | `##[0:16]` bounds used; formal tool must run to confirm proven status |
| Counter-examples reviewed | ❌ NOT RUN | No formal tool executed; see "What Formal Tool Needs" below |

---

## Missing Properties

### 1. Ready Signal Requirements (Consumer Side)
The spec only constrains producer behavior. A complete protocol would also need:
- **Ready stability**: Once `ready=1`, it should not deassert before `valid=1` (no "ready glitch")
- **Ready eventual assertion**: If consumer is ready, it should eventually accept (though this is often an assumption on the consumer side)

```systemverilog
// Missing: Ready should not glitch
property p_ready_no_glitch;
    @(posedge clk) disable iff (!rst_n)
    ready && !valid |=> ready || valid;
endproperty
```

### 2. Data Integrity on Handoff
- No assertion that data is correctly sampled by consumer when `valid && ready`
- Would need a consumer-side register or output to verify

### 3. Maximum Latency Guarantee
- `p_eventually_ready` uses `##[0:16]` — arbitrary bound
- Real designs should specify max latency (e.g., from buffer depth)

### 4. Reset Behavior of Outputs
- No assertion that `valid` is deasserted after reset
- No assertion that `data` is unknown/X after reset

```systemverilog
// Missing: Valid deasserted after reset
property p_valid_low_after_reset;
    @(posedge clk) disable iff (!rst_n)
    $rose(rst_n) |-> !valid;
endproperty
```

---

## Possible Vacuous Passes

| Property | Risk | Mitigation |
|----------|------|------------|
| `p_eventually_ready` | If `valid` never asserted, property vacuously true | Cover property `valid && ready` ensures valid fires |
| `p_consecutive_transactions` | If no transactions occur, vacuously true | Cover property for consecutive transactions |
| `p_valid_no_glitch` | If valid never asserted, vacuously true | Cover property for single-cycle handshake |
| All properties | If assumptions over-constrain (e.g., ready never toggles), no states to check | Review assumption `a_ready_stable_during_backpressure` — may be too restrictive |

### Vacuous Pass Detection
A formal tool would report:
- **Proven**: Property holds for all reachable states
- **Vacuous**: Antecedent never true in any reachable state
- **Counter-example**: Bug found

**Always check for "vacuous" results** — they mean the property didn't actually test anything.

---

## What a Formal Tool Would Need

### 1. DUT to Verify Against
The assertions module must be **bound** to a real DUT implementation:
```systemverilog
bind handshake_dut handshake_assertions #(.DATA_WIDTH(8)) assertions_inst (.*);
```

### 2. Formal Tool Setup (e.g., JasperGold, VC Formal, SymbiYosys)

**For JasperGold:**
```tcl
# Read design and assertions
read_hdl handshake_dut.sv
read_hdl handshake_assertions.sv

# Set top module
set_current_design handshake_dut

# Prove all assertions
prove -all

# Check coverage
coverage -assert
```

**For SymbiYosys (Yosys + SMT):**
```yaml
# handshake.sby
[options]
mode prove
depth 30

[engines]
smtbmc

[script]
read_verilog handshake_dut.sv
read_verilog handshake_assertions.sv
prep -top handshake_dut

[files]
handshake_dut.sv
handshake_assertions.sv
```

### 3. Key Formal Tool Outputs to Review

| Output | Meaning | Action |
|--------|---------|--------|
| **Proven** | Property holds for all reachable states | ✅ Good |
| **Vacuous** | Antecedent never fires | ❌ Add cover / fix assumptions |
| **Counter-example (CEX)** | Bug found | 🐛 Fix DUT or assertion |
| **Bounded Proven** | Holds up to depth, not proven unbounded | Increase depth / use induction |

### 4. Induction for Unbounded Proofs
For safety properties (like `p_valid_holds_until_ready`), tools use **k-induction**:
1. **Base case**: Property holds for first N cycles
2. **Inductive step**: If holds for N, holds for N+1

If induction succeeds → **unbounded proof** (property holds forever).
If only BMC succeeds up to depth → **bounded proof** (may fail at deeper cycles).

---

## Recommendations

1. **Run formal tool** before claiming properties are proven
2. **Check for vacuous results** — every assertion must have a firing cover
3. **Review assumptions** — `a_ready_stable_during_backpressure` may be too strong; consider weakening to `ready` eventually toggles
4. **Add missing consumer-side properties** for complete protocol verification
5. **Document bound choices** — why 16 cycles? Match to FIFO depth or spec

---

## Conclusion

The assertions cover the **4 stated requirements** with appropriate temporal operators and reset handling. The cover properties address the key reachability scenarios.

**However**: Without running a formal tool, **no property is formally proven**. The review identifies:
- 4 missing properties for complete protocol coverage
- Risk of vacuous passes on bounded liveness properties
- Need for consumer-side verification

Next step: Bind to DUT and run formal verification (JasperGold, VC Formal, or SymbiYosys).