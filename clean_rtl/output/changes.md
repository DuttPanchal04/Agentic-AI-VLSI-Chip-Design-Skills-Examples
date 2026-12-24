# Changes: Original RTL → Cleaned RTL

This document explains the important changes made when transforming `timer_original.v` (module `TimerThing`) into `timer_clean.sv` (module `timer`).

---

## 1. Language Modernization: Verilog → SystemVerilog

| Original | Cleaned | Reason |
|----------|---------|--------|
| `module TimerThing(...)` | `module timer #(parameter int DATA_WIDTH = 8) (...)` | Parameterized, lowercase name per convention |
| `reg [7:0] count;` | `logic [DATA_WIDTH-1:0] count;` | `logic` replaces `reg`/`wire`; parameterized width |
| `wire flag;` | (removed) | Redundant signal eliminated |
| `always @(...)` | `always_ff` / `always_comb` | Intent-explicit blocks prevent races |

**Example — Signal Declaration:**
```systemverilog
// Original
reg [7:0] count;
reg [7:0] temp;
wire flag;

// Cleaned
logic [DATA_WIDTH-1:0] count;
logic                  count_at_limit;
```

---

## 2. Assignment Discipline: Blocking vs. Non-Blocking

### Sequential Logic: Non-Blocking (`<=`) Only
```systemverilog
// Original (WRONG - blocking in sequential)
always @(posedge CLK or posedge RESET)
    if (RESET) count = 0;
    else       count = count + 1;

// Cleaned (CORRECT - non-blocking in always_ff)
always_ff @(posedge clk)
    if (rst)   count <= ZERO;
    else       count <= count + 1'b1;
```

**Why:** Blocking assignments in clocked blocks cause simulation races (order-dependent updates). Non-blocking ensures all RHS are read before any LHS updates — matching hardware behavior.

### Combinational Logic: Blocking (`=`) Only
```systemverilog
// Original (WRONG - non-blocking in combinational)
always @(*)
    if (SEL) Q <= count;
    else     Q <= DATA;

// Cleaned (CORRECT - blocking in always_comb)
always_comb begin
    o_q = i_data;     // Default assignment
    if (i_sel)
        o_q = count;
end
```

**Why:** Non-blocking in combinational blocks models "next-cycle" semantics which don't exist without a clock. Blocking assignments execute immediately, matching combinational hardware.

---

## 3. Reset Style: Asynchronous → Synchronous

### Original (Asynchronous — violates spec)
```verilog
always @(posedge CLK or posedge RESET)  // Async reset
    if (RESET) ...
```

### Cleaned (Synchronous Active-High — matches spec)
```systemverilog
always_ff @(posedge clk) begin
    if (rst) begin          // First if = reset check
        count  <= ZERO;     // Constant reset values
        o_done <= 1'b0;
    end else begin
        // Data path in else
    end
end
```

**Impact:**
- Functional spec requires **synchronous** reset — async reset would reset mid-cycle, violating "counter increments on each rising clock edge when enable is high."
- Canonical idiom (`if (rst)` first, constants in reset branch, data in `else`) lets synthesis map `rst` to the flop's dedicated sync-clear pin → better timing, area, and DFT.

---

## 4. Latch Prevention: Complete Output Assignment

### Original (Latch Inferred)
```verilog
always @(*)
    if (SEL == 1)
        Q <= count;
    else
        if (DATA != 0)    // Missing else when DATA == 0
            Q <= DATA;
```
When `SEL=0` and `DATA=0`, `Q` unassigned → **latch inferred**.

### Cleaned (Default Assignment)
```systemverilog
always_comb begin
    o_q = i_data;         // Default: covers SEL=0, DATA=0
    if (i_sel)
        o_q = count;      // Override for SEL=1
end
```
**Guarantees:** `o_q` assigned on every path → no latch, combinational mux inferred.

---

## 5. Parameterization: Hardcoded → Generic

### Original
```verilog
input [7:0] DATA;
input [7:0] LIMIT;
reg [7:0] count;
assign flag = (count == 8'd255);  // Magic number
```

### Cleaned
```systemverilog
parameter int DATA_WIDTH = 8;
input  logic [DATA_WIDTH-1:0] i_data;
input  logic [DATA_WIDTH-1:0] i_limit;
logic [DATA_WIDTH-1:0] count;
localparam logic [DATA_WIDTH-1:0] ZERO = '0;
```
**Benefits:**
- Reusable for 16-bit, 32-bit, etc. via `#(.DATA_WIDTH(16))`
- No magic numbers — `ZERO` self-documents intent
- `i_limit` is programmable per spec; `8'd255` flag removed (not in spec)

---

## 6. Port Ordering & Naming: Convention Compliance

### Original (Random Order)
```verilog
module TimerThing(
    output reg DONE,
    input [7:0] DATA,
    input RESET,
    output reg [7:0] Q,
    input CLK,
    input EN,
    input SEL,
    input [7:0] LIMIT
);
```

### Cleaned (Skill Convention)
```systemverilog
module timer #(
    parameter int DATA_WIDTH = 8
) (
    // 1. Clock
    input  logic                    clk,
    // 2. Reset
    input  logic                    rst,
    // 3. Control inputs
    input  logic                    i_en,
    input  logic                    i_sel,
    // 4. Data inputs
    input  logic [DATA_WIDTH-1:0]   i_data,
    input  logic [DATA_WIDTH-1:0]   i_limit,
    // 5. Control outputs
    output logic                    o_done,
    // 6. Data outputs
    output logic [DATA_WIDTH-1:0]   o_q
);
```
**Convention:** Clock → Reset → Control In → Data In → Control Out → Data Out. Prefixes `i_`/`o_` show direction at a glance.

---

## 7. Redundant Logic Removal

### Original (Dead Code)
```verilog
reg [7:0] temp;
wire flag;

always @(posedge CLK)
    if (RESET == 1) temp = 0;
    else if (EN)    temp = temp + 1;

assign flag = (count == 8'd255);
```

### Cleaned
**Removed entirely.** Neither `temp` (free-running cycle counter) nor `flag` (max-value detect) appears in the functional spec. Spec requirement #10: "Unused or redundant logic must be removed."

---

## 8. Module Header & `default_nettype none`

### Cleaned
```systemverilog
//-----------------------------------------------------------------------------
// Module: timer
// Description: 8-bit programmable timer/counter with synchronous reset,
//              enable, terminal count pulse, and selectable output.
//-----------------------------------------------------------------------------
`default_nettype none

module timer ...
...
endmodule

`default_nettype wire
```

**Why:**
- Header documents purpose and interface for maintainers.
- `` `default_nettype none `` catches typos (undeclared identifiers error instead of silently becoming 1-bit wires).

---

## 9. Inline Assertions for Protocol Invariants

Added in `synthesis translate_off` region:
```systemverilog
// DONE pulses for exactly one cycle
assert (!(o_done && $past(o_done)));

// Counter holds when EN=0
if (!i_en) assert ($stable(count));

// Counter increments when EN=1 and not at limit
if (i_en && !count_at_limit) assert (count == $past(count) + 1);

// Counter wraps at limit
if (i_en && count_at_limit) assert (count == ZERO);

// Q never X/Z
assert (!$isunknown(o_q));
```

**Why:** Catches bugs in simulation that lint/synthesis miss. Disabled for synthesis so they don't affect netlist.

---

## 10. DONE Pulse Logic: Clean One-Cycle Pulse

### Original (Race-Prone)
```verilog
if (EN == 1) begin
    if (count == LIMIT) begin
        count = 0;
        DONE = 1;      // Blocking assignment
    end else begin
        count = count + 1;
        DONE = 0;
    end
end else
    DONE = 0;
```

### Cleaned (Race-Free)
```systemverilog
always_ff @(posedge clk) begin
    if (rst) begin
        o_done <= 1'b0;
    end else begin
        o_done <= 1'b0;          // Default: deassert
        if (i_en) begin
            if (count_at_limit) begin
                count  <= ZERO;
                o_done <= 1'b1;  // Pulse for one cycle
            end else
                count <= count + 1'b1;
        end
    end
end
```
**Key:** Default `o_done <= 1'b0` in the `else` branch ensures DONE is high **only** in the cycle where `count_at_limit && i_en`. Non-blocking assignments eliminate races.

---

## Summary of Change Categories

| Category | Files Affected | Lines Changed |
|----------|----------------|---------------|
| Language modernization | timer_clean.sv | All |
| Assignment discipline | timer_clean.sv | ~25 |
| Reset style | timer_clean.sv | ~15 |
| Latch prevention | timer_clean.sv | ~10 |
| Parameterization | timer_clean.sv | ~15 |
| Port ordering/naming | timer_clean.sv | ~20 |
| Dead code removal | timer_clean.sv | -12 (temp, flag) |
| Header & nettype | timer_clean.sv | +8 |
| Assertions | timer_clean.sv | +25 |
| DONE pulse fix | timer_clean.sv | ~10 |

The cleaned RTL is **functionally compliant** with the spec, **race-free**, **lint-clean**, and **synthesis-friendly**.