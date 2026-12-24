# SystemVerilog Coding Explanation — Parameterized N-Stage Pipeline

This document explains the important SystemVerilog constructs used in `pipeline.sv`, with beginner-friendly explanations and examples from the design.

**Note:** The final implementation uses a workaround for iverilog compatibility — separate `valid_pipe`/`data_pipe` arrays internally, with a packed struct only at the output. The explanations below show both the ideal pattern (packed struct array) and the practical workaround.

---

## 1. `logic` versus `reg` versus `wire`

### The One Rule
**Use `logic` for all RTL signals in new SystemVerilog code.**

| Signal Type | Old Verilog | SystemVerilog |
|-------------|-------------|---------------|
| Flip-flop output | `reg` | `logic` |
| Combinational output | `reg` | `logic` |
| Continuous assignment | `wire` | `logic` |
| Module input port | `wire` | `logic` |
| Module output port | `reg`/`wire` | `logic` |

### Why `logic`?
- **Single type**: Replaces both `reg` and `wire`
- **4-state**: Supports 0, 1, X, Z (same as `reg`)
- **Compiler enforcement**: Rejects multiple drivers on the same signal
- **No false implications**: `reg` does NOT mean "register" — it just means "procedurally assigned"

### Examples from `pipeline.sv`

```systemverilog
// All signals use logic — inputs, outputs, internal arrays
input  logic             clk;
input  logic             rst_n;
input  logic             valid_in;
input  logic [WIDTH-1:0] data_in;
output logic             valid_out;
output logic [WIDTH-1:0] data_out;

logic             valid_pipe [0:STAGES-1];  // array of logic
logic [WIDTH-1:0] data_pipe  [0:STAGES-1];  // array of logic
```

> **No `reg` or `wire` appears in the design.** This is the modern SystemVerilog pattern.

---

## 2. `always_ff` versus `always_comb`

### `always_ff` — Clocked Sequential Logic
Use for **flip-flops and registers**. The sensitivity list must contain only edge events.

```systemverilog
always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        valid_pipe[i] <= 1'b0;
        data_pipe[i]  <= '0;
    end else if (i == 0) begin
        valid_pipe[i] <= valid_in;
        data_pipe[i]  <= data_in;
    end else begin
        valid_pipe[i] <= valid_pipe[i-1];
        data_pipe[i]  <= data_pipe[i-1];
    end
end
```

**Key rules:**
- **Non-blocking assignment (`<=`)** only — never use `=` in `always_ff`
- Sensitivity list: `posedge clk` + `negedge rst_n` (async reset)
- Compiler checks: Errors if sensitivity list is wrong

### `always_comb` — Combinational Logic
Use for **pure combinational logic** (no clocks).

```systemverilog
always_comb begin
    stage_out.valid = valid_pipe[STAGES-1];
    stage_out.data  = data_pipe[STAGES-1];
end
```

**Key rules:**
- **Blocking assignment (`=`)** only
- Automatic sensitivity: all read signals are included
- Latch check: Tool warns if any output undriven on some path
- Default assignment at top of block prevents accidental latches

### In `pipeline.sv`
- `always_ff` used for all pipeline registers (sequential)
- `always_comb` used only for output struct construction (combinational, no extra latency)

---

## 3. Blocking (`=`) versus Non-blocking (`<=`) Assignments

| Assignment | Use In | Behavior |
|------------|--------|----------|
| `=` (blocking) | `always_comb` | Executes immediately; next statement sees new value |
| `<=` (non-blocking) | `always_ff` | Schedules update at end of time step; all RHS read old values |

### Why This Matters
```systemverilog
// CORRECT: Non-blocking in always_ff
always_ff @(posedge clk) begin
    a <= b;
    b <= a;   // Swaps a and b correctly
end

// WRONG: Blocking in always_ff — simulation/synthesis mismatch!
always_ff @(posedge clk) begin
    a = b;
    b = a;    // Both get old b value — BUG
end
```

### In `pipeline.sv`
```systemverilog
// Sequential — non-blocking
always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        valid_pipe[i] <= 1'b0;
        data_pipe[i]  <= '0;
    end else if (i == 0) begin
        valid_pipe[i] <= valid_in;
        data_pipe[i]  <= data_in;
    end else begin
        valid_pipe[i] <= valid_pipe[i-1];
        data_pipe[i]  <= data_pipe[i-1];
    end
end

// Combinational — blocking
always_comb begin
    stage_out.valid = valid_pipe[STAGES-1];
    stage_out.data  = data_pipe[STAGES-1];
end
```

---

## 4. Packed Structs

### What Is a Packed Struct?
A **packed struct** concatenates all fields into a single contiguous bit vector (like a bus). It is synthesizable and behaves like a wide `logic` signal.

```systemverilog
typedef struct packed {
    logic             valid;      // 1 bit (MSB)
    logic [WIDTH-1:0] data;       // WIDTH bits (LSB)
} stage_t;  // Total width = 1 + WIDTH bits
```

### Key Properties
- **MSB-first**: First declared field = most significant bits (IEEE 1800-2017 §7.4.1)
- **Single driver rule**: The entire struct is one `logic` variable — cannot drive fields from separate `always` blocks
- **Slice access**: `stage_out.valid` and `stage_out.data` work naturally
- **Assignment**: `stage_out <= {valid_pipe[STAGES-1], data_pipe[STAGES-1]}` packs both fields

### Ideal Pattern (for vendor tools like VCS/Questa/Xsim)
```systemverilog
typedef struct packed {
    logic             valid;
    logic [WIDTH-1:0] data;
} stage_t;

stage_t stage [0:STAGES-1];  // Array of packed structs

// One always_ff drives the whole struct — no multiple-driver error
always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)      stage[i] <= '0;
    else if (i == 0) stage[i] <= {valid_in, data_in};
    else             stage[i] <= stage[i-1];
end
```

### Practical Workaround (for iverilog compatibility)
Icarus Verilog has a bug with packed struct arrays. The working implementation uses separate arrays internally:

```systemverilog
// Internal storage — separate arrays (works in all tools)
logic             valid_pipe [0:STAGES-1];
logic [WIDTH-1:0] data_pipe  [0:STAGES-1];

// Output as packed struct (combinational — no extra pipeline stage)
stage_t stage_out;
always_comb begin
    stage_out.valid = valid_pipe[STAGES-1];
    stage_out.data  = data_pipe[STAGES-1];
end

assign valid_out = stage_out.valid;
assign data_out  = stage_out.data;
```

### Why Packed Struct Here?
The spec requires grouping `valid` and `data` together. A packed struct:
- Guarantees they move through the pipeline **together** (same clock edge)
- Avoids multiple-driver errors (one `always_ff` drives the whole struct)
- Is synthesizable and maps to a single register bank

---

## 5. Generate-For and `genvar`

### Purpose
Create **N identical hardware copies** at elaboration time, where N is a parameter.

```systemverilog
genvar i;
generate
    for (i = 0; i < STAGES; i++) begin : gen_pipe
        if (i == 0) begin : gen_stage_0
            // First stage: load from inputs
            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n) begin
                    valid_pipe[0] <= 1'b0;
                    data_pipe[0]  <= '0;
                end else begin
                    valid_pipe[0] <= valid_in;
                    data_pipe[0]  <= data_in;
                end
            end
        end else begin : gen_stage_n
            // Subsequent stages: propagate from previous
            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n) begin
                    valid_pipe[i] <= 1'b0;
                    data_pipe[i]  <= '0;
                end else begin
                    valid_pipe[i] <= valid_pipe[i-1];
                    data_pipe[i]  <= data_pipe[i-1];
                end
            end
        end
    end
endgenerate
```

### How It Works
| Concept | Explanation |
|---------|-------------|
| `genvar i` | Elaboration-time loop variable (not a runtime signal) |
| `generate` block | Evaluated at compile/elaboration time |
| `i` is constant | Each iteration has a fixed `i` value known at elaboration |
| `generate-if` | `i==0` branch statically selected for first iteration |
| Label `gen_pipe` | Required for hierarchical references and waveform debugging |

### Stage-by-Stage Expansion (STAGES=4)
```systemverilog
// i=0: First stage loads from inputs
always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) begin valid_pipe[0]<=0; data_pipe[0]<=0; end
    else        begin valid_pipe[0]<=valid_in; data_pipe[0]<=data_in; end

// i=1: Second stage loads from stage[0]
always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) begin valid_pipe[1]<=0; data_pipe[1]<=0; end
    else        begin valid_pipe[1]<=valid_pipe[0]; data_pipe[1]<=data_pipe[0]; end

// i=2: Third stage loads from stage[1]
always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) begin valid_pipe[2]<=0; data_pipe[2]<=0; end
    else        begin valid_pipe[2]<=valid_pipe[1]; data_pipe[2]<=data_pipe[1]; end

// i=3: Fourth stage loads from stage[2]
always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) begin valid_pipe[3]<=0; data_pipe[3]<=0; end
    else        begin valid_pipe[3]<=valid_pipe[2]; data_pipe[3]<=data_pipe[2]; end
```

Each becomes a separate physical register in hardware.

---

## 6. Parameter Validation

### Why Validate Parameters?
Catch invalid configurations **at elaboration** with a clear error message, not at simulation or synthesis.

```systemverilog
initial begin
    assert (STAGES >= 1)
        else $fatal(1, "pipeline: STAGES must be >= 1, got %0d", STAGES);
    assert (WIDTH >= 1)
        else $fatal(1, "pipeline: WIDTH must be >= 1, got %0d", WIDTH);
end
```

### How It Works
- `initial` block runs once at time 0 (elaboration)
- `assert` checks condition; if false, `$fatal(1, ...)` terminates with error
- Error message includes the actual parameter value for easy debugging

### In `pipeline.sv`
Both `STAGES` and `WIDTH` are validated. Invalid values like `STAGES=0` or `WIDTH=0` produce:
```
Error: pipeline: STAGES must be >= 1, got 0
```

> **Note:** `$fatal` and `parameter int` are not supported by Yosys 0.9. For synthesis with open-source tools, use `parameter` (no `int`) and omit `$fatal` (vendor tools support full syntax).

---

## 7. Multiple-Driver Problem Avoidance

### The Problem
SystemVerilog enforces **single-driver** per `logic` variable. Even struct fields count:

```systemverilog
// WRONG — multiple drivers on same packed struct!
typedef struct packed { logic valid; logic [7:0] data; } pkt_t;
pkt_t pkt;

always_ff @(posedge clk) pkt.valid <= 1'b1;  // Driver 1
always_ff @(posedge clk) pkt.data  <= 8'h00; // Driver 2 — COMPILE ERROR
```

### The Solution (Used in `pipeline.sv`)
**One `always_ff` drives the entire struct (ideal) or related fields together (workaround):**

```systemverilog
// IDEAL: Single always_ff drives whole packed struct
always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)      stage[i] <= '0;
    else if (i == 0) stage[i] <= {valid_in, data_in};
    else             stage[i] <= stage[i-1];
end

// WORKAROUND: Single always_ff drives both valid_pipe[i] and data_pipe[i]
always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        valid_pipe[i] <= 1'b0;
        data_pipe[i]  <= '0;
    end else if (i == 0) begin
        valid_pipe[i] <= valid_in;
        data_pipe[i]  <= data_in;
    end else begin
        valid_pipe[i] <= valid_pipe[i-1];
        data_pipe[i]  <= data_pipe[i-1];
    end
end
```

Both `valid` and `data` fields are updated in the same block — no multiple-driver error.

---

## 8. Design Choices Summary

| Choice | Rationale |
|--------|-----------|
| Packed struct for valid+data | Keeps them together, single driver, synthesizable |
| `generate-for` with `genvar` | Clean parameterized replication, no copy-paste |
| `always_ff` with async reset | Standard sequential pattern, tool-enforced |
| Non-blocking `<=` in `always_ff` | Required for correct sequential semantics |
| `initial assert` + `$fatal` | Early, clear parameter validation (vendor tools) |
| No ready/backpressure | Per spec constraint — simple valid-only pipeline |
| Label `gen_pipe` / `gen_stage_0` | Enables hierarchical waveform inspection |
| Separate arrays for iverilog | Works around packed struct array bug |

---

## Quick Reference: Signal Declaration Patterns

```systemverilog
// Input ports
input  logic             clk;
input  logic             rst_n;
input  logic             valid_in;
input  logic [WIDTH-1:0] data_in;

// Output ports
output logic             valid_out;
output logic [WIDTH-1:0] data_out;

// Packed struct type (for output)
typedef struct packed {
    logic             valid;
    logic [WIDTH-1:0] data;
} stage_t;

// Internal pipeline storage (separate arrays for tool compatibility)
logic             valid_pipe [0:STAGES-1];
logic [WIDTH-1:0] data_pipe  [0:STAGES-1];

// Output stage as packed struct (combinational)
stage_t stage_out;
always_comb begin
    stage_out.valid = valid_pipe[STAGES-1];
    stage_out.data  = data_pipe[STAGES-1];
end

assign valid_out = stage_out.valid;
assign data_out  = stage_out.data;
```

All signals use `logic` — no `reg` or `wire` anywhere.

---

## Further Reading
- `references/data-types.md` — Complete type system reference
- `references/always-blocks.md` — Detailed always block comparison
- `references/generate-constructs.md` — Generate edge cases and patterns
- `examples/pipeline.sv` — Simpler pipeline example (no valid signal)
- `examples/tb_pipeline.sv` — Self-checking testbench pattern