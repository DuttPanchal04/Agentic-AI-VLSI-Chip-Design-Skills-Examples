# FSM Design Notes — Two-Road Traffic Light Controller

## 1. State Definitions

| State Name | Encoding (One-Hot) | Description |
|------------|-------------------|-------------|
| `NS_GREEN`   | `5'b00001` | North-South: GREEN; East-West: RED (initial/reset state) |
| `NS_YELLOW`  | `5'b00010` | North-South: YELLOW; East-West: RED |
| `EW_GREEN`   | `5'b00100` | East-West: GREEN; North-South: RED |
| `EW_YELLOW`  | `5'b01000` | East-West: YELLOW; North-South: RED |
| `ALL_RED`    | `5'b10000` | Both roads: RED (emergency state) |

**Total states:** 5

---

## 2. State Transition Table

| Current State | Emergency | Phase Done | Next State | Notes |
|---------------|-----------|------------|------------|-------|
| NS_GREEN      | 1         | X          | ALL_RED    | Emergency priority |
| NS_GREEN      | 0         | 1          | NS_YELLOW  | Normal progression |
| NS_GREEN      | 0         | 0          | NS_GREEN   | Hold |
| NS_YELLOW     | 1         | X          | ALL_RED    | Emergency priority |
| NS_YELLOW     | 0         | 1          | EW_GREEN   | Normal progression |
| NS_YELLOW     | 0         | 0          | NS_YELLOW  | Hold |
| EW_GREEN      | 1         | X          | ALL_RED    | Emergency priority |
| EW_GREEN      | 0         | 1          | EW_YELLOW  | Normal progression |
| EW_GREEN      | 0         | 0          | EW_GREEN   | Hold |
| EW_YELLOW     | 1         | X          | ALL_RED    | Emergency priority |
| EW_YELLOW     | 0         | 1          | NS_GREEN   | Cycle complete |
| EW_YELLOW     | 0         | 0          | EW_YELLOW  | Hold |
| ALL_RED       | 1         | X          | ALL_RED    | Stay in emergency |
| ALL_RED       | 0         | X          | NS_GREEN   | Emergency cleared, resume at NS_GREEN |
| (Illegal)     | X         | X          | ALL_RED    | Safe recovery default |

---

## 3. State Diagram

```
                    ┌─────────────────────────────────────┐
                    │             EMERGENCY               │
                    │  (from any normal state, priority)  │
                    └──────────────────┬──────────────────┘
                                       │
                    ┌──────────────────▼──────────────────┐
                    │                                   │
         ┌──────────┴──────────┐             ┌──────────┴──────────┐
         │                     │             │                     │
    ┌────┴────┐           ┌────┴────┐   ┌────┴────┐           ┌────┴────┐
    │ NS_GREEN│           │NS_YELLOW│   │EW_GREEN │           │EW_YELLOW│
    │  (init) │           │         │   │         │           │         │
    └────┬────┘           └────┬────┘   └────┬────┘           └────┬────┘
         │ phase_done          │ phase_done   │ phase_done        │ phase_done
         ▼                     ▼              ▼                   ▼
    ┌────┴────┐           ┌────┴────┐   ┌────┴────┐           ┌────┴────┐
    │NS_YELLOW│◄──────────│EW_GREEN │   │EW_YELLOW│──────────►│NS_GREEN │
    └─────────┘           └─────────┘   └─────────┘           └─────────┘
         │                     ▲              │                   │
         │                     │              │                   │
         └─────────────────────┴──────────────┴───────────────────┘
                                    │
                           ┌────────┴────────┐
                           │    ALL_RED      │
                           │  (emergency)    │
                           └────────┬────────┘
                                    │
                           ┌────────┴────────┐
                           │ !emergency      │
                           └─────────────────┘
```

---

## 4. Output Table (Moore Machine)

| State       | ns_red | ns_yellow | ns_green | ew_red | ew_yellow | ew_green |
|-------------|--------|-----------|----------|--------|-----------|----------|
| NS_GREEN    | 0      | 0         | **1**    | **1**  | 0         | 0        |
| NS_YELLOW   | 0      | **1**     | 0        | **1**  | 0         | 0        |
| EW_GREEN    | **1**  | 0         | 0        | 0      | 0         | **1**    |
| EW_YELLOW   | **1**  | 0         | 0        | 0      | **1**     | 0        |
| ALL_RED     | **1**  | 0         | 0        | **1**  | 0         | 0        |
| (Illegal)   | **1**  | 0         | 0        | **1**  | 0         | 0        |

**Key observations:**
- Only one road has GREEN or YELLOW at any time (mutually exclusive)
- The other road always shows RED during normal operation
- ALL_RED shows RED on both roads (safe state)
- Default/illegal state also drives ALL_RED (fail-safe)

---

## 5. State Encoding Choice and Reasoning

### Chosen Encoding: **One-Hot** (5 bits for 5 states)

```systemverilog
typedef enum logic [4:0] {
    NS_GREEN   = 5'b00001,
    NS_YELLOW  = 5'b00010,
    EW_GREEN   = 5'b00100,
    EW_YELLOW  = 5'b01000,
    ALL_RED    = 5'b10000
} state_t;
```

### Why One-Hot?

| Factor | Assessment |
|--------|------------|
| **State count** | 5 states (≤ 32) — well within one-hot sweet spot |
| **Target** | No specific FPGA/ASIC target given; one-hot is FPGA-friendly default |
| **Timing** | No decode stage — state bit directly enables transition logic |
| **Area** | 5 FFs vs 3 FFs (binary) — negligible on modern FPGAs |
| **Debug** | Waveforms show exactly one bit set; easy to read |
| **Illegal states** | 27 unused encodings → `default` case catches all, safe recovery to ALL_RED |

### Alternative Considered: Binary (3 bits)

```systemverilog
// Binary alternative (not chosen)
typedef enum logic [2:0] {
    NS_GREEN   = 3'd0,
    NS_YELLOW  = 3'd1,
    EW_GREEN   = 3'd2,
    EW_YELLOW  = 3'd3,
    ALL_RED    = 3'd4
} state_t;
```

**Why not binary:**
- Requires 3-bit decoder on every transition (adds LUT levels on FPGA)
- 3 unused encodings (5, 6, 7) still need `default` handling
- No area advantage significant enough at 5 states
- One-hot is Vivado's default for ≤32 states anyway

### Gray/Johnson Encoding
- Not applicable: FSM has non-sequential transitions (ALL_RED can be entered from any state)
- Gray's single-bit-change property only holds for linear sequences

---

## 6. Emergency Priority Implementation

### Priority Logic in Next-State Block

```systemverilog
always_comb begin
    next_state = state;
    unique case (state)
        NS_GREEN: begin
            if (emergency)        next_state = ALL_RED;  // Priority 1
            else if (phase_done)  next_state = NS_YELLOW; // Priority 2
        end
        // ... similar for other states
        ALL_RED: begin
            if (!emergency)       next_state = NS_GREEN;  // Exit on deassert
        end
    endcase
end
```

### How Priority Is Enforced

1. **Emergency checked FIRST** in every normal state — before `phase_done`
2. **Emergency overrides `phase_done`** — even if both asserted simultaneously, `emergency` wins
3. **ALL_RED is absorbing while emergency=1** — no exit until `emergency` deasserts
4. **Exit condition** — only when `emergency` goes low, transition to `NS_GREEN` (spec requirement)

### Timing Behavior

| Scenario | Behavior |
|----------|----------|
| Emergency asserted during NS_GREEN | Immediate transition to ALL_RED (next clock) |
| Emergency + phase_done same cycle | Emergency wins → ALL_RED |
| Emergency deasserted in ALL_RED | Next clock → NS_GREEN |
| Emergency pulsed (1 cycle) | Enters ALL_RED for 1 cycle, then NS_GREEN |

---

## 7. Latch Avoidance and Illegal State Handling

### Default Assignments Before Case (Output Block)

```systemverilog
always_comb begin
    // Defaults — ALL outputs assigned here
    ns_red = 1'b0; ns_yellow = 1'b0; ns_green = 1'b0;
    ew_red = 1'b0; ew_yellow = 1'b0; ew_green = 1'b0;

    case (state)
        // ... overrides per state
    endcase
end
```

**Result:** Zero latches — every output has a value in every simulation timestep.

### Default Case in Next-State Logic

```systemverilog
default: next_state = ALL_RED;
```

- Catches all 27 unused one-hot encodings
- Recovers to safe state (ALL_RED) instead of unknown
- Documented as "Illegal state → safe recovery"

### `always_comb` vs `always @*`

- Used `always_comb` (SystemVerilog) — implicit sensitivity + time-0 evaluation
- Guarantees outputs update when inputs change, no missing sensitivity bugs

---

## 8. Reset Strategy

```systemverilog
always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        state <= NS_GREEN;  // Named state, not '0
    else
        state <= next_state;
end
```

- **Active-low asynchronous reset** (spec requirement)
- **Named reset state** (`NS_GREEN`) — readable, not raw bits
- **Async reset** — immediate state initialization, no clock wait
- Matches project convention (all FFs use same reset style)

---

## 9. Three-Process Architecture Summary

| Process | Block Type | Purpose |
|---------|------------|---------|
| 1 | `always_ff @(posedge clk or negedge rst_n)` | State register — sequential, reset |
| 2 | `always_comb` | Next-state logic — combinational, priority encoded |
| 3 | `always_comb` | Moore outputs — combinational, default-before-case |

**Benefits:**
- Clean separation for lint, CDC analysis, code coverage
- Output logic purely combinational — zero output latency from state change
- Easy to add registered outputs later if needed (separate `always_ff` from `next_state`)
- Each process independently verifiable