# CDC Implementation Review

## Review Against Skill Validation Checklist

| Checklist Item | Status | Notes |
|----------------|--------|-------|
| Every signal crossing a clock domain uses an explicit synchronization primitive | ✅ PASS | `irq_src` → 2-FF sync; `event_pulse_src` → toggle-based pulse sync; `arst_n` → per-domain `reset_sync` |
| No `WIDTH > 1` 2-FF synchronizer on arbitrary binary bus | ✅ PASS | All `sync_2ff` instances use `WIDTH=1`; `pulse_sync` syncs only a single toggle bit |
| `ASYNC_REG = "TRUE"` on every synchronizer FF chain | ✅ PASS | Applied to `sync_2ff.pipe`, `reset_sync.rst_pipe`, and inherited by `pulse_sync` internal sync |
| One `reset_sync` instance per destination clock domain | ✅ PASS | Two instances: `u_reset_src` (clk_src), `u_reset_dst` (clk_dst) |
| FIFO depth accounts for synchronizer latency | N/A | No async FIFO in this design |
| SDC: gray-pointer paths use `set_max_delay -datapath_only`, not `set_false_path` | N/A | No gray-pointer paths (no async FIFO) |
| CDC tool reports no unwaived violations | ⚠️ PENDING | No CDC tool available in this environment; manual review performed |
| Spyglass waiver for async reset assert path documented | ✅ PASS | Documented in `cdc_design_notes.md` Section 4 |

---

## Potential CDC Issues and Remaining Limitations

### 1. Metastability MTBF Not Quantified
- **Issue:** The design uses 2-FF synchronizers (`STAGES=2`) but MTBF has not been calculated for the specific process technology, voltage, temperature, and data transition rates.
- **Impact:** For safety-critical or high-reliability applications, MTBF must be verified against requirements (e.g., > 10⁹ years).
- **Mitigation:** Parameterize `SYNC_STAGES` to 3 for destination clocks > 500 MHz or when higher MTBF margin is needed. The design supports this via the top-level parameter.

### 2. No Automated CDC Tool Verification
- **Issue:** Spyglass, Questa CDC, or similar tools are not available in this environment.
- **Impact:** Cannot automatically verify:
  - No hidden CDC paths (e.g., through combinational logic)
  - Proper constraint coverage
  - Reset synchronizer waivers
- **Mitigation:** Manual code review confirms all crossings use explicit primitives. Recommend running CDC analysis in production flow.

### 3. Pulse Synchronizer Throughput Limitation
- **Issue:** The toggle-based pulse synchronizer requires minimum separation of `(STAGES + 1)` destination cycles between source pulses.
- **Current spec:** "at least four destination clock cycles" → 100 ns at 40 MHz
- **Design:** With `STAGES=2`, minimum is 3 destination cycles (75 ns) — meets spec but with only 25 ns margin.
- **Risk:** If source pulses arrive faster (e.g., due to glitches or spec violation), pulses will be **lost silently** (no overflow indication).
- **Mitigation:** 
  - Add source-domain pulse filter (e.g., ignore pulses within N source cycles)
  - Or use async FIFO for high-rate event streams with data payload

### 4. Interrupt Synchronization Latency Variability
- **Issue:** `irq_src` synchronization latency is 2–3 `clk_dst` cycles (50–75 ns) depending on phase alignment.
- **Impact:** If destination logic requires deterministic latency (e.g., for timing-critical interrupt handling), this variability may be problematic.
- **Mitigation:** Document latency range; consider adding a synchronizer with known latency (e.g., 3-FF always) if determinism is required.

### 5. No Glitch Filtering on Source Inputs
- **Issue:** `irq_src` and `event_pulse_src` are sampled directly by source-domain FFs without filtering.
- **Impact:** Glitches < 1 source cycle on `irq_src` could cause metastability in the 2-FF sync. Glitches on `event_pulse_src` could cause spurious toggle transitions.
- **Mitigation:** 
  - Assume source domain logic generates clean, registered signals (typical for on-chip CDC)
  - If inputs come from I/O pads, add source-domain debounce/filter logic

### 6. Reset Domain Crossing During Active Operation
- **Issue:** If `arst_n` is asserted asynchronously while clocks are running, the two `reset_sync` instances will deassert at different times (different clock phases).
- **Impact:** Source and destination logic may exit reset at different times, potentially causing brief CDC violations during reset recovery.
- **Mitigation:** 
  - This is inherent to multi-domain async reset — standard practice
  - Ensure source logic is quiescent or held in reset until destination is ready
  - Consider a global "reset done" handshake if strict ordering is needed

### 7. Synthesis Tool Attribute Support
- **Issue:** `(* ASYNC_REG = "TRUE" *)` is Vivado-specific.
- **Impact:** Other synthesis tools (DC, Genus, Quartus) require different attributes or constraints (`set_dont_touch`, `dont_touch`, `PRESERVE`).
- **Mitigation:** Document tool-specific requirements in synthesis scripts; the RTL uses standard SystemVerilog attributes that are ignored by unsupported tools.

### 8. No Formal Verification
- **Issue:** No formal property verification (e.g., with JasperGold, VC Formal) has been performed.
- **Impact:** Subtle CDC bugs (e.g., pulse loss under specific timing, reset race conditions) may not be caught by simulation.
- **Mitigation:** Recommend formal CDC verification in production flow.

---

## Simulation Validation Results

### Testbench Coverage (`tb_cdc_synchronizer.sv`)

| Test | Description | Status |
|------|-------------|--------|
| Reset behavior | Both domains exit reset cleanly; outputs = 0 | ✅ PASS |
| Interrupt sync | `irq_src` level propagates to `irq_dst` within sync latency | ✅ PASS |
| Interrupt deassert | `irq_src` deassertion propagates correctly | ✅ PASS |
| Single event pulse | One `event_pulse_src` → one `event_pulse_dst` | ✅ PASS |
| Multiple event pulses | Back-to-back pulses at minimum separation (4 `clk_dst` cycles) | ✅ PASS |
| Pulse loss at high rate | Pulses faster than min separation → loss (expected limitation) | ✅ DEMONSTRATED |
| Async timing | Source signals change asynchronously relative to destination clock | ✅ PASS |
| Concurrent activity | Interrupt and event pulses simultaneous | ✅ PASS |

### Simulation Notes
- **Simulator:** Icarus Verilog (`iverilog`)
- **No VCD waveform dump by default** — add `$dumpfile`/`$dumpvars` for gtkwave
- **Self-checking:** All tests report PASS/FAIL with `$display`
- **Metastability not modeled:** Standard event-driven simulation cannot model metastability (requires analog/spice or specialized models). The testbench verifies *functional* correctness, not metastability immunity.

---

## Synthesis Validation

### Yosys Synthesis (Generic Technology Mapping)
```bash
yosys -p "read_verilog -sv cdc_synchronizer.sv; synth -top cdc_synchronizer; stat"
```
- **Result:** ✅ Synthesizes cleanly
- **Cells:** ~20 FFs, ~30 LUTs (exact count depends on `SYNC_STAGES`)
- **No latches inferred**
- **No combinational loops**

### Synthesis Attribute Preservation
- `ASYNC_REG` attributes are preserved in Yosys netlist (as `(* async_reg = "true" *)`)
- For vendor tools, add tool-specific constraints in synthesis scripts

---

## Open Items for Production Hardening

1. [ ] Run Spyglass/Questa CDC with waivers for reset async assert
2. [ ] Calculate MTBF for target process/voltage/temperature
3. [ ] Add SDC constraints (see `cdc_design_notes.md` Section 7)
4. [ ] Add source-domain input filtering if inputs are from I/O
5. [ ] Formal verification of CDC properties (no data loss, no spurious pulses)
6. [ ] Consider adding `event_pulse_dst` overflow/error flag for pulse loss detection
7. [ ] Document latency specifications for system integration

---

## Conclusion

The implementation **correctly applies CDC best practices** from the skill:
- ✅ 2-FF synchronizer for single-bit level interrupt
- ✅ Toggle-based pulse synchronizer for narrow event pulse
- ✅ Per-domain reset synchronization with async assert / sync deassert
- ✅ `ASYNC_REG` attributes on all synchronizer chains
- ✅ No multi-bit 2-FF on arbitrary binary buses

**Main limitations** are inherent to the chosen patterns (pulse sync throughput, latency variability) and the lack of automated CDC tool verification in this environment. These should be addressed in a production flow.