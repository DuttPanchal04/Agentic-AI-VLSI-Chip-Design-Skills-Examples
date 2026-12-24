# Assertion Explanation

This document explains each property in `handshake_assertions.sv`, the temporal operators used, and the difference between `assert`, `assume`, and `cover`.

---

## 1. Temporal Operators Used

| Operator | Name | Meaning |
|----------|------|---------|
| `@(posedge clk)` | Clocking event | Property evaluated on rising clock edge |
| `disable iff (!rst_n)` | Reset disable | Property disabled when reset is active (low) |
| `\|->` | Overlapping implication | If antecedent true, consequent evaluated **same cycle** |
| `\|=>` | Non-overlapping implication | If antecedent true, consequent evaluated **next cycle** |
| `##N` | Fixed delay | Consequent must hold exactly N cycles later |
| `##[M:N]` | Range delay | Consequent must hold between M and N cycles later |
| `$stable(sig)` | Stability | Signal value unchanged from previous cycle |
| `$rose(sig)` | Rising edge | Signal transitioned from 0 to 1 |
| `$isunknown(sig)` | X/Z check | Signal contains unknown (X) or high-Z |

### Key Distinction: `|->` vs `|=>`

```systemverilog
// Overlapping: consequent checked in SAME cycle as antecedent
a |-> b    // If a is true at cycle N, b must be true at cycle N

// Non-overlapping: consequent checked in NEXT cycle
a |=> b    // If a is true at cycle N, b must be true at cycle N+1
```

---

## 2. Difference Between `assert`, `assume`, and `cover`

### `assert property (p)`
- **Purpose**: Prove that the DUT *guarantees* a property
- **Target**: DUT outputs / internal behavior
- **Formal tool action**: Attempts to **prove** property holds for all reachable states
- **Failure**: Counter-example shows a bug in the DUT

### `assume property (p)`
- **Purpose**: Constrain the environment / inputs
- **Target**: DUT inputs (environment behavior)
- **Formal tool action**: **Restricts** the state space to only states where property holds
- **Failure**: If assumption is false, the proof is **vacuously true** (no states to check)

### `cover property (p)`
- **Purpose**: Prove that a scenario is **reachable**
- **Target**: Any condition (typically antecedents of assertions)
- **Formal tool action**: Attempts to find **at least one trace** satisfying the property
- **Failure**: Property is **unreachable** (dead code, over-constrained assumptions)

### Critical Rule
> **Inputs** → `assume`  
> **Outputs** → `assert`  
> **Reachability** → `cover`

Mixing these up is Anti-pattern #3 in the skill guide.

---

## 3. Property-by-Property Explanation

### Assumptions

#### `a_reset_initial`
```systemverilog
assume property (@(posedge clk) disable iff (!rst_n)
    $rose(!rst_n) |-> ##1 rst_n);
```
- **Meaning**: When reset is released (rising edge of `!rst_n`), it stays released for at least one cycle.
- **Why**: Prevents formal tool from exploring glitchy reset sequences that don't match real hardware.

#### `a_ready_stable_during_backpressure`
```systemverilog
assume property (@(posedge clk) disable iff (!rst_n)
    valid && !ready |=> $stable(ready));
```
- **Meaning**: While producer holds `valid=1` and consumer has `ready=0`, the consumer cannot toggle `ready`.
- **Why**: Models realistic consumer behavior — once backpressuring, it doesn't randomly flip ready.

---

### Assertions (Protocol Requirements)

#### `p_valid_holds_until_ready` — **Requirement 1**
```systemverilog
property p_valid_holds_until_ready;
    @(posedge clk) disable iff (!rst_n)
    valid && !ready |=> valid;
endproperty
```
- **Requirement**: "When valid=1 and ready=0, valid must remain asserted in the next clock cycle."
- **Operator**: `|=>` (non-overlapping) — checks **next cycle**
- **Why**: Producer cannot drop `valid` before consumer asserts `ready`. This is the fundamental ready-valid rule.

#### `p_data_stable_during_backpressure` — **Requirement 2**
```systemverilog
property p_data_stable_during_backpressure;
    @(posedge clk) disable iff (!rst_n)
    valid && !ready |=> $stable(data);
endproperty
```
- **Requirement**: "When valid=1 and ready=0, data must remain stable in the next clock cycle."
- **Operator**: `$stable(data)` — built-in function, true if data unchanged from previous cycle
- **Why**: Data must not change while consumer is not ready (backpressure).

#### `p_eventually_ready` — **Requirement 3**
```systemverilog
property p_eventually_ready;
    @(posedge clk) disable iff (!rst_n)
    valid |-> ##[0:16] ready;
endproperty
```
- **Requirement**: "A transaction is accepted when valid=1 and ready=1."
- **Operator**: `|->` with `##[0:16]` — overlapping implication with bounded delay (0 to 16 cycles)
- **Why**: Guarantees liveness — if producer asserts valid, consumer must eventually assert ready within a reasonable bound (16 cycles). Without this, formal tool could "wait forever" and property would vacuously pass.

#### `p_consecutive_transactions` — **Requirement 4**
```systemverilog
property p_consecutive_transactions;
    @(posedge clk) disable iff (!rst_n)
    (valid && ready) |=> (valid |-> ##[0:16] ready);
endproperty
```
- **Requirement**: "The design must support consecutive transactions."
- **Meaning**: After a completed handshake (valid && ready), the next cycle can start a new transaction that also completes.
- **Why**: Verifies the protocol doesn't deadlock or require idle cycles between transactions.

#### `p_valid_no_glitch` — **Additional**
```systemverilog
property p_valid_no_glitch;
    @(posedge clk) disable iff (!rst_n)
    valid |=> valid || ready;
endproperty
```
- **Meaning**: If `valid=1` this cycle, next cycle it must either stay `valid=1` OR `ready=1` must have occurred.
- **Why**: Prevents valid from deasserting without a handshake (a "glitch").

---

### Cover Properties (Reachability)

Each cover property proves that an important scenario can actually occur.

| Cover | Scenario | Why Important |
|-------|----------|---------------|
| `valid && ready` | Single-cycle handshake | Basic operation works |
| `valid && !ready ##[1:4] ready` | Backpressure resolved | Consumer can stall then accept |
| `(valid && ready) ##1 (valid && ready)` | Consecutive transactions | Pipeline works without bubbles |
| `valid && !ready ##[2:5] ready` | Extended backpressure | Deep stall handling |
| `!rst_n ##1 rst_n ##[1:5] (valid && ready)` | Reset recovery | System works after reset |

---

## 4. How Reset is Handled

### `disable iff (!rst_n)`

Every concurrent property uses:
```systemverilog
@(posedge clk) disable iff (!rst_n)
```

**Behavior:**
- When `rst_n == 0` (reset active): Property is **disabled** — not checked, no failure possible
- When `rst_n == 1` (reset released): Property is **enabled** — checked normally

**Why this matters:**
- Without `disable iff`, reset assertion would trigger false failures because signals are in unknown (X) state during reset
- The property only applies to **functional operation** after reset
- The assumption `a_reset_initial` ensures reset is cleanly released

### Alternative: `disable iff ($rose(rst_n))`
Some designs use synchronous reset. The pattern would be:
```systemverilog
@(posedge clk) disable iff (rst)  // active-high synchronous reset
```

---

## Summary

| Property Type | Count | Purpose |
|---------------|-------|---------|
| Assumptions | 2 | Constrain environment (reset, ready behavior) |
| Assertions | 5 | Verify protocol requirements (4 req + 1 extra) |
| Covers | 5 | Prove reachability of key scenarios |

All concurrent properties use `disable iff (!rst_n)` for clean reset handling. Each assertion has a paired cover showing its antecedent is reachable.