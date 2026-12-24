# CDC Design Notes: Asynchronous Interrupt and Event Synchronizer

## 1. Selected CDC Structures

### 1.1 Level-Sensitive Interrupt (`irq_src` → `irq_dst`)
**Structure:** 2-FF Synchronizer (`sync_2ff` module)
- **Stages:** 2 (configurable to 3 via `SYNC_STAGES` parameter for >500 MHz destinations)
- **Attributes:** `(* ASYNC_REG = "TRUE" *)` on the pipeline register array
- **Width:** 1 bit (safe for single-bit signals)

**Why 2-FF synchronizer?**
- The interrupt is a **single-bit, level-sensitive** control signal
- It changes slowly relative to both clock domains (held for multiple cycles)
- A 2-FF synchronizer provides sufficient MTBF for typical applications
- Industry-standard pattern for single-bit CDC

### 1.2 Event Pulse (`event_pulse_src` → `event_pulse_dst`)
**Structure:** Toggle-Based Pulse Synchronizer (`pulse_sync` module)
- **Mechanism:** Source domain toggles a flip-flop on each pulse → 2-FF sync of toggle to destination → edge detect in destination domain generates single-cycle pulse
- **Stages:** 2 (configurable via `SYNC_STAGES`)
- **Attributes:** `(* ASYNC_REG = "TRUE" *)` on internal 2-FF synchronizer

**Why toggle-based pulse synchronizer?**
- The source event is a **narrow, single-cycle pulse** in the 100 MHz domain (10 ns wide)
- The destination clock is 40 MHz (25 ns period) — a direct 2-FF sync would miss pulses that fall between destination edges
- Toggle approach is **frequency-ratio independent**: works for slow-to-fast, fast-to-slow, and similar-frequency crossings
- Guarantees exactly one destination-cycle pulse per accepted source event
- No pulses lost (provided source pulse ≥ 1 source cycle and min separation is met)

### 1.3 Reset Synchronization
**Structure:** Per-Domain Reset Synchronizer (`reset_sync` module)
- **Mechanism:** Async assert (immediate), sync deassert (2-FF pipeline)
- **Instances:** Two — one for `clk_src` domain, one for `clk_dst` domain
- **Attributes:** `(* ASYNC_REG = "TRUE" *)` on the reset pipeline

**Why independent reset synchronizers?**
- Reset deassertion is asynchronous to both clock domains
- A single global async reset net would cause metastability on deassertion in each domain
- Per-domain synchronizers ensure clean, synchronous release of reset in each domain
- CDC tools flag async assert on first FF — this is intentional and waived

---

## 2. Source and Destination Clock Domains

| Property | Source Domain | Destination Domain |
|----------|---------------|-------------------|
| Clock | `clk_src` | `clk_dst` |
| Frequency | 100 MHz | 40 MHz |
| Period | 10 ns | 25 ns |
| Relationship | **Asynchronous** — no fixed phase relationship, independent oscillators/PLLs |
| Reset | `rst_src_n` (synchronized from `arst_n`) | `rst_dst_n` (synchronized from `arst_n`) |

**Key implications:**
- 100 MHz → 40 MHz is a **fast-to-slow** crossing for the interrupt
- The 10 ns source pulse is **narrower than the 25 ns destination period**
- This is precisely why a simple 2-FF sync fails for pulses and toggle-based sync is required

---

## 3. Metastability and Why Synchronization is Necessary

### What is Metastability?

When a flip-flop samples an input signal that is **changing during its setup/hold window** (the aperture around the clock edge), the output can enter a **metastable state** — an unstable equilibrium between logic 0 and 1 where:
- The output voltage hovers at an intermediate level (not valid 0 or 1)
- The resolution time is **unbounded** (theoretically infinite, practically exponential distribution)
- Downstream logic may see different values depending on threshold, causing **corrupted state**

### Why CDC Causes Metastability

In asynchronous clock domains:
- There is **no guaranteed phase relationship** between `clk_src` and `clk_dst`
- A signal changing in the source domain can arrive at the destination FF **at any time relative to the destination clock edge**
- The destination FF's setup/hold window is a tiny fraction of the clock period
- **Eventually, a transition will fall in the aperture** — metastability is statistically inevitable

### MTBF (Mean Time Between Failures)

MTBF for a single synchronizer stage:
```
MTBF = (e^(t_res / τ)) / (f_clk × f_data × T₀)
```
Where:
- `t_res` = resolution time available (clock period - setup - clock uncertainty)
- `τ` = technology-dependent metastability time constant
- `f_clk` = destination clock frequency
- `f_data` = data transition frequency
- `T₀` = technology-dependent constant

**Adding a second stage exponentially increases MTBF** — the second FF samples the first FF's output *after* it has had one full clock period to resolve.

### Why We Need Synchronizers

| Without Synchronizer | With 2-FF Synchronizer |
|---------------------|------------------------|
| Metastability propagates directly to destination logic | First FF absorbs metastability; second FF samples resolved value |
| Corrupted state machines, data corruption, system failure | MTBF > system lifetime (typically 10⁹+ years with 2 stages) |
| CDC tools flag violations | Clean CDC analysis (with proper constraints) |

---

## 4. Reset Strategy

### Per-Domain Reset Synchronization

```
arst_n (async, active-low)
    │
    ├──→ reset_sync (clk_src) ──→ rst_src_n ──→ Source domain logic
    │
    └──→ reset_sync (clk_dst) ──→ rst_dst_n ──→ Destination domain logic
```

### Reset Synchronizer Operation

```systemverilog
always_ff @(posedge clk_dst or negedge async_rst_n) begin
    if (!async_rst_n)
        rst_pipe <= 2'b00;      // Async assert: immediate, no clock needed
    else
        rst_pipe <= {rst_pipe[0], 1'b1};  // Sync deassert: shifts 1s over 2 cycles
end
assign sync_rst_n = rst_pipe[1];
```

### Key Properties

1. **Async Assert:** When `arst_n` goes low, `sync_rst_n` goes low **immediately** (no clock edge required) — safe for emergency reset
2. **Sync Deassert:** When `arst_n` goes high, `sync_rst_n` goes high **after 2 destination clock edges** — guarantees all FFs in the domain exit reset synchronously
3. **Per-Domain:** Each clock domain gets its own `reset_sync` instance, driven by the same `arst_n` but clocked by its local clock

### CDC Tool Handling

- The async assert path (D pin of first FF) **will be flagged** by CDC tools (Spyglass, Questa CDC)
- This is **correct by design** — the assert is intentionally asynchronous
- **Waiver required:**
  ```tcl
  waive -rule {CDC_RESET_SIGNAL} -comment "Async assert intended; sync deassert via reset_sync"
  ```
- **SDC constraint for first-stage D pin:**
  ```tcl
  set_false_path -to [get_pins -hierarchical -filter {NAME =~ */rst_pipe[0]/D}]
  ```

---

## 5. Limitations of the Event-Transfer Mechanism

### 5.1 Minimum Pulse Separation

The toggle-based pulse synchronizer **cannot accept back-to-back pulses** without minimum separation:

- Source must not re-pulse until the previous toggle is visible in the destination domain
- Minimum separation: **`(STAGES + 1)` destination clock cycles**
- For `STAGES = 2`, `clk_dst = 40 MHz` (25 ns): **≥ 3 × 25 ns = 75 ns** between source pulses
- In source cycles (100 MHz, 10 ns): **≥ 8 source cycles** between pulses
- **Spec requirement:** "at least four destination clock cycles" → **100 ns minimum** (conservative, meets requirement)

### 5.2 Single Pulse In-Flight

- Only **one pulse can be in-flight** at a time
- If source pulses faster than the minimum separation, **pulses will be lost** (no buffering)
- Not suitable for high-rate event streams — use async FIFO for that

### 5.3 Pulse Width Requirements

- Source pulse must be **≥ 1 full source clock cycle** (10 ns at 100 MHz)
- Narrower pulses (glitches) may not be captured by the source-domain toggle FF
- This is acceptable for "event pulse" semantics (intentional single-cycle assertions)

### 5.4 Latency

- **Interrupt (`irq_src`):** 2–3 destination cycles (sync_2ff latency)
- **Event pulse (`event_pulse_src`):** Variable, typically **3–5 destination cycles**
  - Source: toggle on next `clk_src` edge (≤ 10 ns)
  - Sync: 2 `clk_dst` edges (≤ 50 ns)
  - Edge detect: 1 `clk_dst` edge (25 ns)
  - Total: **~3–5 destination cycles** (75–125 ns)

### 5.5 No Data Payload

- The event pulse synchronizer transfers **only the occurrence** of an event
- No associated data — for data + event, use async FIFO or req/ack handshake

---

## 6. Synthesis Attributes Summary

| Module/Instance | Attribute | Purpose |
|-----------------|-----------|---------|
| `sync_2ff.pipe` | `(* ASYNC_REG = "TRUE" *)` | Vivado: place FFs adjacent, prevent logic insertion |
| `reset_sync.rst_pipe` | `(* ASYNC_REG = "TRUE" *)` | Same for reset pipeline |
| `pulse_sync.u_sync.pipe` | Inherited from `sync_2ff` | Applied to internal synchronizer |

**For Synopsys DC / Cadence Genus:** Add `set_dont_touch` / `dont_touch` on synchronizer cells in synthesis scripts.

---

## 7. Timing Constraints (SDC) Overview

### Interrupt Path (`irq_src` → `irq_dst`)
```tcl
# False path on async input to first synchronizer FF
set_false_path -from [get_ports irq_src] -to [get_pins -hierarchical *u_irq_sync*pipe[0]/D]
# Max delay on synchronizer chain (optional, for routing control)
set_max_delay -datapath_only 25 -from [get_pins *u_irq_sync*pipe[0]/D] -to [get_pins *u_irq_sync*pipe[1]/D]
```

### Pulse Sync Toggle Path (`toggle_src` → `toggle_dst_q`)
```tcl
# False path on async toggle to first sync FF
set_false_path -from [get_pins *u_pulse_sync*toggle_src] -to [get_pins *u_pulse_sync*u_sync*pipe[0]/D]
```

### Reset Synchronizer Paths
```tcl
# False path on async assert (first FF D pin) — per domain
set_false_path -to [get_pins *u_reset_src*rst_pipe[0]/D]
set_false_path -to [get_pins *u_reset_dst*rst_pipe[0]/D]
```

> **Note:** `set_false_path` is correct here because the *data* paths are asynchronous by design. We do NOT use `set_false_path` on FIFO gray-pointer or handshake data paths — those use `set_max_delay -datapath_only`.