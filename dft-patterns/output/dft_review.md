# DFT Readiness Review — `dft_candidate.v`

**Module:** `dft_candidate`  
**Date:** 2026-11-25  
**Reviewer:** Automated DFT analysis  
**Scope:** RTL-level DFT rule checks (scan, ATPG, test-mode provisions)

---

## Executive Summary

The module `dft_candidate` contains **three DFT rule violations** that will cause `dft_drc` failures and prevent scan insertion / ATPG from achieving coverage targets. All three are well-known anti-patterns documented in the `dft-patterns` skill references.

| # | Violation | Severity | DFT DRC Category |
|---|-----------|----------|------------------|
| 1 | Combinational clock gating (`clk & enable`) | Critical | `clock_drc` |
| 2 | Async reset without test-mode bypass | Critical | `reset_drc` |
| 3 | Inferred transparent latch (`temp`) | Critical | `data_drc` / coverage |

> **Note:** This review identifies RTL-level problems. It does **not** claim that DFT insertion, ATPG coverage, or sign-off were achieved. Those require DFT Compiler / Modus / Tessent runs on the synthesized netlist with test protocols, pattern generation, and simulation verification.

---

## Detailed Findings

### Violation 1: Combinational Clock Gating

**Location:** Line 12  
```verilog
assign gated_clk = clk & enable;
```

**Why it breaks DFT:**
- Scan shift requires a free-running, controllable clock at every flop in the chain.
- The `enable` signal is functional logic; during test it may be 0, gating off the clock and breaking the scan chain.
- ATPG cannot shift patterns into/out of flops clocked by `gated_clk` when `enable = 0`.
- DFT tools flag this as `clock_drc` violation: "Clock not controllable in test mode."

**Recommended Correction:**
Replace with a library **Integrated Clock Gate (ICG)** cell that has a **Test Enable (TE)** pin. The TE pin is driven by the global `test_mode` / `scan_enable` signal so the gate becomes transparent during scan shift.

```systemverilog
// RTL intent (tool replaces with ICG + TE during synthesis/DFT)
wire gated_clk;
assign gated_clk = clk & enable;  // Functional intent only

// Synthesis/DFT insertion converts to:
// ICG u_icg (.CLK(clk), .EN(enable), .TE(test_mode), .ECLK(gated_clk));
```

**RTL-level provision:** Declare a `test_mode` input at the top level and ensure the clock-gating construct is recognizable by the DFT tool (use `/* synthesis preserve */` or vendor-specific `(* dont_touch = "true" *)` on the enable logic if needed). The actual ICG insertion is a DFT-tool step; the RTL must not hard-code a combinational gate.

---

### Violation 2: Asynchronous Reset Without Test-Mode Bypass

**Location:** Lines 15–20  
```verilog
always @(posedge gated_clk or negedge rst_n) begin
    if (!rst_n)
        data_out <= 4'b0000;
    else
        data_out <= data_in;
end
```

**Why it breaks DFT:**
- During scan shift (`scan_enable = 1`), the async reset `rst_n` must be **deasserted** (held at 1). If `rst_n` toggles or is asserted during shift, the scan chain contents are corrupted — every flop clears on the async edge.
- Functional `rst_n` may come from a PLL lock, POR circuit, or external pin that is not controllable during test.
- DFT `reset_drc` requires every async reset to have a **test-mode mux** so the tool can force it inactive during scan.

**Recommended Correction:**
Add a test-mode mux on the reset path. The DFT tool will replace this with a mux driven by `test_mode`.

```systemverilog
// RTL with test-mode provision (tool inserts mux)
wire rst_n_test = rst_n | test_mode;  // Deassert reset in test mode

always @(posedge gated_clk or negedge rst_n_test) begin
    if (!rst_n_test)
        data_out <= 4'b0000;
    else
        data_out <= data_in;
end
```

> **Alternative:** Some flows prefer `rst_n_test = test_mode ? 1'b1 : rst_n;` — same intent. The key is that `test_mode = 1` forces the reset inactive.

---

### Violation 3: Inferred Transparent Latch

**Location:** Lines 23–28  
```verilog
reg [3:0] temp;

always @(*) begin
    if (enable)
        temp = data_in;
end
```

**Why it breaks DFT:**
- `temp` is not assigned when `enable = 0` → synthesizer infers a **level-sensitive transparent latch**.
- Latches are **not scannable** by standard mux-scan (they have no clock edge to capture scan data).
- During scan shift, a transparent latch races data through combinatorially, breaking the shift chain.
- ATPG cannot control/observe the latch output → `data_drc` violation and coverage loss.
- This is the #1 DFT DRC blocker per the `dft-patterns` skill anti-patterns list.

**Recommended Correction:**
Complete the combinational assignment (add `else`) or, if sequential logic was intended, use a proper clocked flop.

```systemverilog
// Option A: Complete combinational assignment (no latch)
always @(*) begin
    if (enable)
        temp = data_in;
    else
        temp = 4'b0000;  // Or hold: temp = temp; (but this creates a latch too!)
end

// Option B: Make it a synchronous flop (scannable)
always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        temp <= 4'b0000;
    else if (enable)
        temp <= data_in;
end
```

> **Rule:** Every `always @(*)` or `always_comb` must assign the target in **all** branches. Lint tools (`spyglass`, `vcspy`, `ascentlint`) catch this; run them before DFT.

---

## Concept Explanations

### Scan Flip-Flops and Scan Chains

A **scan flip-flop** replaces a regular flop with a 2:1 mux on its D input:
- **Functional mode (`SE = 0`):** D = functional data path.
- **Shift mode (`SE = 1`):** D = `scan_in` (from previous flop in chain).

All scan flops are chained: `SI → FF1 → FF2 → … → FFN → SO`. This gives ATPG direct **controllability** (shift any value into any flop) and **observability** (shift any flop's value out to SO) without adding thousands of I/O pins.

### Shift Mode vs Capture Mode

| Mode | `scan_enable` | Activity |
|------|---------------|----------|
| **Shift** | 1 | All flops form a serial chain; one bit shifts per clock cycle. Patterns are scanned in; responses scanned out. |
| **Capture** | 0 | Flops sample their functional D inputs for **one (or a few) functional clock cycle(s)**. This captures the circuit's response to the shifted-in stimulus. |

A typical ATPG pattern = **Shift → Capture → Shift** (shift in stimulus, capture response, shift out result).

### Stuck-at Fault Testing

**Model:** Any net is permanently stuck at logic 0 (SA0) or logic 1 (SA1), modeling opens/shorts to rails.  
**Detection:** ATPG generates a pattern that (1) drives the node to the opposite value, (2) propagates the effect to an observable output.  
**Target:** ≥ 99% test coverage is standard sign-off.  
**Limitation:** Misses speed-related defects (slow transitions), bridging between nets, resistive opens.

### Transition Fault Testing

**Model:** A net transitions slower than specified — **slow-to-rise** or **slow-to-fall**. Models resistive vias, marginal drive strength.  
**Detection:** Requires a **two-vector (launch-capture) pair** at **functional clock frequency** (at-speed test). First vector sets starting value; second demands a transition. If the transition doesn't complete before the capture edge, the fault is detected.  
**Target:** ≥ 95–99% depending on node.  
**Why it matters:** Catches "marginal" defects that pass stuck-at but fail in the field. Dominant failure mode at advanced nodes (≤ 28 nm).

---

## Recommended RTL Changes Summary

| Issue | Fix at RTL | DFT Tool Action |
|-------|------------|-----------------|
| Combinational clock gate | Declare `test_mode` input; write intent as `clk & enable` (tool inserts ICG+TE) | Replaces with `CKLNQD`/`ICG` cell with TE pin tied to `test_mode` |
| Async reset | Mux reset: `rst_n_test = rst_n \| test_mode` | Inserts reset mux; forces reset inactive during scan |
| Inferred latch | Complete assignment or convert to synchronous flop | Flop becomes scannable; latch eliminated |

---

## Next Steps (Beyond This Review)

1. **Run lint** (`make lint` or vendor equivalent) to catch latches, combinational loops, X-sources.
2. **Run `dft_drc`** in DFT Compiler / Modus / Tessent on the synthesized netlist.
3. **Insert DFT** (`insert_dft`) — scan chains, ICGs, reset muxes, lock-up latches for cross-domain chains.
4. **Generate ATPG patterns** for stuck-at + transition models.
5. **Simulate patterns** at gate level with SDF back-annotation (verify at-speed capture).
6. **Review coverage reports** — analyze AU/UT/ND faults; fix RTL or add test points if needed.
7. **Insert MBIST** for any embedded memories (none in this module).
8. **Verify JTAG boundary scan** compliance if chip has pins.

---

*This review covers RTL-level DFT readiness only. It does not substitute for DFT tool DRC, insertion, ATPG, or sign-off flows.*