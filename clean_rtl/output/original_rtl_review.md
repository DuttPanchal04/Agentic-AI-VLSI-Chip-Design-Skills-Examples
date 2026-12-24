# Original RTL Review: TimerThing

## Overview
This document identifies problems in the original `timer_original.v` (module `TimerThing`) and explains their impact on correctness, synthesizability, and maintainability.

---

## Identified Problems

### 1. **Uses Legacy `reg`/`wire` Keywords Instead of `logic`**
**Location:** Lines 12-14
```verilog
reg [7:0] count;
reg [7:0] temp;
wire flag;
```
**Impact:** 
- `reg` and `wire` are Verilog-2001 constructs that obscure the actual hardware being inferred.
- SystemVerilog's `logic` type can represent both combinational and sequential signals, eliminating the artificial distinction.
- Modern lint tools flag `reg`/`wire` in new code as a style violation.

---

### 2. **Bare `always @(...)` Instead of `always_ff`/`always_comb`**
**Location:** Lines 16, 46, 61
```verilog
always @(posedge CLK or posedge RESET)  // Line 16
always @(*)                             // Line 46
always @(posedge CLK)                   // Line 61
```
**Impact:**
- Bare `always` blocks disable the synthesizer's intent checking.
- `always_comb` auto-builds the sensitivity list, preventing read-write races.
- `always_ff` ensures only sequential logic is present; lint catches combinational logic accidentally placed inside.
- `always_latch` makes intentional latches explicit.

---

### 3. **Blocking Assignments (`=`) in Sequential Logic**
**Location:** Lines 20, 21, 22, 30, 31, 35, 36, 41, 64, 67
```verilog
count = 0;      // Line 20
DONE = 0;       // Line 21
temp = 0;       // Line 22
count = 0;      // Line 30
DONE = 1;       // Line 31
count = count + 1;  // Line 35
DONE = 0;       // Line 36
DONE = 0;       // Line 41
temp = 0;       // Line 64
temp = temp + 1;    // Line 67
```
**Impact:**
- **Simulation/synthesis mismatch**: Blocking assignments in clocked blocks execute immediately, so register updates become order-dependent. Different simulators (or same simulator with different compile flags) can produce different results.
- Violates Cummings' NBA Guideline #1: "When modeling sequential logic, use non-blocking assignments."
- Synthesis may infer different logic than what simulation shows.

---

### 4. **Non-Blocking Assignments (`<=`) in Combinational Logic**
**Location:** Lines 50, 56
```verilog
Q <= count;   // Line 50
Q <= DATA;    // Line 56
```
**Impact:**
- Non-blocking assignments in combinational blocks model "next-cycle" behavior, but combinational logic has no clock.
- Creates simulation races: the RHS is read in the current time slot, LHS updates in the NBA region — but with no clock edge to separate them, this is undefined.
- Violates Cummings' NBA Guideline #3: "When modeling combinational logic with an `always` block, use blocking assignments."

---

### 5. **Latch Inference in Output Logic**
**Location:** Lines 46-59
```verilog
always @(*)
begin
    if (SEL == 1)
    begin
        Q <= count;
    end
    else
    begin
        if (DATA != 0)    // Missing else when DATA == 0
        begin
            Q <= DATA;
        end
    end
end
```
**Impact:**
- When `SEL == 0` AND `DATA == 0`, `Q` is not assigned → synthesizer infers a latch to hold the previous value.
- Latches break DFT (scan insertion), complicate STA (time borrowing), and capture glitches.
- Functional spec requires "Q must always have a valid combinational value" — a latch violates this.

---

### 6. **Incorrect Reset Style (Async vs. Sync)**
**Location:** Line 16
```verilog
always @(posedge CLK or posedge RESET)
```
**Impact:**
- Functional spec explicitly states: "RESET is synchronous and active-high."
- The code implements **asynchronous** active-high reset (sensitivity to `posedge RESET`).
- Async reset on FPGA is discouraged (Xilinx recommends sync); async reset nets can glitch and cause spurious resets.
- Synchronous reset maps to the flop's dedicated sync-clear pin, giving better timing and area.

---

### 7. **Multiple Drivers for Output `Q`**
**Location:** Line 5 (`output reg [7:0] Q`) + Lines 46-59
**Impact:**
- `Q` is declared as `output reg` (implying sequential assignment) but driven from a combinational `always @(*)` block.
- In SystemVerilog, this is a multiple-driver error. In Verilog, it synthesizes but creates ambiguity: is `Q` a flop output or a combinational mux output?
- The spec says Q is combinational (SEL selects between counter and DATA), so it should be `output logic` driven from `always_comb`.

---

### 8. **Port Ordering Violates Convention**
**Current Order:**
```
output DONE, input DATA, input RESET, output Q, input CLK, input EN, input SEL, input LIMIT
```
**Expected Order (per skill):**
1. Clock(s) → `CLK`
2. Reset(s) → `RESET`
3. Control inputs → `EN`, `SEL`
4. Data inputs → `DATA`, `LIMIT`
5. Control outputs → `DONE`
6. Data outputs → `Q`

**Impact:**
- Inconsistent port order makes instantiation error-prone and reduces readability.
- Tool-generated templates expect standard ordering.

---

### 9. **Port Naming Lacks `i_`/`o_` Prefixes**
**Impact:**
- No visual distinction between inputs and outputs at the call site.
- Harder to grep for signal direction in large designs.
- Convention: `i_name` for inputs, `o_name` for outputs.

---

### 10. **No Parameterization (Magic Numbers)**
**Location:** Lines 3, 9, 12, 13, 70
```verilog
[7:0] DATA        // Line 3
[7:0] LIMIT       // Line 9
reg [7:0] count   // Line 12
reg [7:0] temp    // Line 13
8'd255            // Line 70
```
**Impact:**
- Hardcoded 8-bit width cannot be reused for other widths.
- `8'd255` is a magic number with no semantic meaning (appears to be a max-value flag).
- Parameters enable reuse, verification at different widths, and override via `defparam` or instantiation.

---

### 11. **Redundant/Unused Logic (`temp` and `flag`)**
**Location:** Lines 13, 14, 61-70
```verilog
reg [7:0] temp;
wire flag;
...
always @(posedge CLK) begin
    if (RESET == 1) temp = 0;
    else if (EN) temp = temp + 1;
end
assign flag = (count == 8'd255);
```
**Impact:**
- `temp` counts clock cycles when EN is high — not in the functional spec.
- `flag` asserts when counter reaches 255 — not in spec (spec uses programmable `LIMIT`).
- Dead logic wastes area, power, and verification effort.
- Spec requirement #10: "Unused or redundant logic must be removed."

---

### 12. **Missing `default_nettype none`**
**Impact:**
- Typos in signal names implicitly declare 1-bit wires instead of causing compile errors.
- Example: `counnt <= count + 1;` would create a new wire `counnt` instead of erroring.

---

### 13. **No Module Header/Description**
**Impact:**
- No documentation of purpose, interface, or assumptions.
- Violates the skill's validation checklist: "Module header has Description block."

---

### 14. **Inconsistent Case Style**
**Examples:** `TimerThing`, `DONE`, `DATA`, `RESET`, `Q`, `CLK`, `EN`, `SEL`, `LIMIT`, `count`, `temp`, `flag`
**Impact:**
- Mixed case styles reduce readability.
- Convention: module `lowercase_with_underscores`, ports `i_name`/`o_name`, parameters `UPPER_CASE`, signals `lowercase`.

---

### 15. **DONE Pulse Logic May Not Produce Clean One-Cycle Pulse**
**Location:** Lines 26-42
```verilog
if (EN == 1) begin
    if (count == LIMIT) begin
        count = 0;
        DONE = 1;
    end else begin
        count = count + 1;
        DONE = 0;
    end
end else begin
    DONE = 0;
end
```
**Impact:**
- When `count == LIMIT` and `EN == 1`, `DONE` goes high for that cycle.
- Next cycle: if `EN` still high, `count` is now 0, so `DONE` goes low — correct one-cycle pulse.
- **But**: uses blocking assignments, so simulation behavior is race-dependent.
- Also, if `LIMIT == 0`, counter reaches LIMIT immediately → `DONE` pulses every cycle while `EN=1`. This may be intended but should be documented.

---

## Summary of Critical Issues

| Severity | Issue | Consequence |
|----------|-------|-------------|
| **Critical** | Blocking in sequential | Sim/synth mismatch, races |
| **Critical** | Non-blocking in combinational | Simulation races, undefined behavior |
| **Critical** | Latch on Q | Incorrect hardware, DFT/STA failure |
| **Critical** | Async reset (spec says sync) | Functional deviation from spec |
| **High** | Multiple drivers on Q | Synthesis ambiguity |
| **High** | Redundant temp/flag logic | Area/power waste, spec violation |
| **High** | No parameterization | No reuse, magic numbers |
| **Medium** | Missing `default_nettype none` | Silent typo bugs |
| **Medium** | Port naming/ordering | Maintainability, instantiation errors |
| **Low** | No module header | Documentation gap |

---

## Recommendation
Rewrite the module following the **Clean RTL** skill guidelines:
1. Use `logic` throughout, `always_ff`/`always_comb`
2. Non-blocking in sequential, blocking in combinational
3. Synchronous active-high reset with canonical idiom
4. Parameterize data width
5. Remove `temp` and `flag`
6. Fix output mux to assign Q in all paths (default assignment)
7. Add `default_nettype none`, module header, proper port order/names
8. Add assertions for protocol invariants