# Waveform Analysis: counter_buggy

## 1. Unexpected Signal Behavior

**Observation**: At simulation time 0, the reset signal `rst` is asserted (1), but the counter output `count` shows `X` (unknown) instead of 0.

| Time | clk | rst | enable | count |
|------|-----|-----|--------|-------|
| 0    | 0   | 1   | 0      | **X** (unexpected) |
| 5    | ↑   | 1   | 0      | 0     |
| 10   | 0   | 0   | 1      | 0     |
| 15   | ↑   | 0   | 1      | 1     |
| 25   | ↑   | 0   | 1      | 2     |
| ...  |     |     |        | ...   |

The count remains unknown for the first 5 time units despite reset being active. It only becomes 0 at the first positive clock edge (time 5).

## 2. Debugging Hypothesis

**Hypothesis**: The RTL implements **synchronous reset** (reset sampled only at clock edges), but the testbench expects **asynchronous reset** behavior where the register initializes immediately when reset is asserted, independent of the clock.

## 3. Root Cause Trace

**Source in RTL** (`counter_buggy.v:8-13`):

```verilog
always @(posedge clk) begin
    if (rst)
        count <= 4'd0;
    else if (enable)
        count <= count + 1'b1;
end
```

The sensitivity list contains only `posedge clk`. The `rst` signal is evaluated *inside* the block but does not trigger the block itself. This makes the reset **synchronous** — the assignment `count <= 4'd0` only occurs at a clock edge.

At time 0:
- Testbench drives `rst = 1` (blocking assignment in initial block)
- No clock edge has occurred yet
- The `always` block has not executed
- `count` retains its uninitialized Verilog default (`X`)

At time 5 (first posedge):
- Block executes, sees `rst == 1`
- Assigns `count <= 0`
- `count` becomes 0

## 4. Recommended Correction

**Minimal fix**: Make the reset asynchronous by adding `posedge rst` to the sensitivity list.

```verilog
always @(posedge clk or posedge rst) begin
    if (rst)
        count <= 4'd0;
    else if (enable)
        count <= count + 1'b1;
end
```

This change:
- Adds only `or posedge rst` to the sensitivity list (one token change)
- Preserves all existing logic (reset priority, enable behavior, non-blocking assignments)
- Makes reset take effect immediately when asserted, eliminating the `X` at time 0
- Matches common practice for system-level resets in synthesizable RTL

## 5. Verification of Fix (Expected Waveform After Fix)

| Time | clk | rst | enable | count |
|------|-----|-----|--------|-------|
| 0    | 0   | 1   | 0      | **0** (immediate reset) |
| 5    | ↑   | 1   | 0      | 0     |
| 10   | 0   | 0   | 1      | 0     |
| 15   | ↑   | 0   | 1      | 1     |
| ...  |     |     |        | ...   |

The `X` at time 0 is eliminated; count is 0 from the moment reset is asserted.