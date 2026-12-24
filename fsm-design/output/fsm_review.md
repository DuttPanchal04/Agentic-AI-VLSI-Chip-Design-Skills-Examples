# FSM Review — Traffic Controller FSM

Review of `traffic_controller_fsm.sv` against the **FSM Design Skill Validation Checklist** (from `references/code-review-checklist.md`).

---

## Section 1 — Reset and Power-Up Safety

| # | Check | Status | Evidence |
|---|-------|--------|----------|
| R1 | State register has a reset | ✅ PASS | `always_ff @(posedge clk or negedge rst_n)` with `if (!rst_n) state <= NS_GREEN;` |
| R2 | Reset drives a known, named state | ✅ PASS | `state <= NS_GREEN` (not `'0` or `'x`) |
| R3 | Async vs sync reset matches project convention | ✅ PASS | Async active-low reset used consistently (spec requirement) |
| R4 | Reset release is glitch-free | ⚠️ N/A | External assumption — `rst_n` assumed from synchronized source |

---

## Section 2 — Latch Inference

| # | Check | Status | Evidence |
|---|-------|--------|----------|
| L1 | Every output has default assignment before `case` | ✅ PASS | All 6 outputs assigned to `'0` before `case (state)` in output block |
| L2 | `always_comb` used (not `always @*`) | ✅ PASS | Both combinational blocks use `always_comb` |
| L3 | `default` branch in every `case` | ✅ PASS | Next-state block has `default: next_state = ALL_RED;` |
| L4 | Synthesis lint shows zero "latch inferred" | ⚠️ NOT RUN | No synthesis tool available in environment; code structure guarantees no latches |

**Note:** The default-before-case pattern in the output block ensures L1 is satisfied for all 6 output signals. The next-state block initializes `next_state = state` (hold) before the case, satisfying the equivalent for next_state.

---

## Section 3 — Handshake Correctness

| # | Check | Status | Evidence |
|---|-------|--------|----------|
| H1 | Handshake outputs driven from FSM output block | ⚠️ N/A | No AXI/ready-valid handshakes in this design |
| H2 | VALID not gated by READY | ⚠️ N/A | No handshake signals |
| H3 | VALID held until READY | ⚠️ N/A | No handshake signals |
| H4 | All channels reviewed | ⚠️ N/A | No handshake signals |
| H5 | Outputs driven in every reachable state | ✅ PASS | Default assignments + explicit per-state overrides cover all 5 states + default |

---

## Section 4 — Coding Style Bugs

| # | Check | Status | Evidence |
|---|-------|--------|----------|
| S1 | Three-process style (or justified two-process) | ✅ PASS | Three distinct processes: state register, next-state, outputs |
| S2 | `typedef enum` used for state type | ✅ PASS | `typedef enum logic [4:0] { ... } state_t;` |
| S3 | No blocking assignments in `always_ff` | ✅ PASS | Only non-blocking `<=` in state register |
| S4 | No non-blocking in `always_comb` | ✅ PASS | Only blocking `=` in both combinational blocks |
| S5 | `next_state` initialized to `state` before `case` | ✅ PASS | `next_state = state;` as first line in next-state block |

---

## Section 5 — Functional Completeness

| # | Check | Status | Evidence |
|---|-------|--------|----------|
| F1 | Every state reachable from reset | ✅ PASS | Reset → NS_GREEN → NS_YELLOW → EW_GREEN → EW_YELLOW → NS_GREEN (cycle); emergency from any → ALL_RED |
| F2 | Every state has an exit path | ✅ PASS | All normal states exit on `phase_done` or `emergency`; ALL_RED exits on `!emergency` |
| F3 | Error/recovery state exists | ✅ PASS | `ALL_RED` serves as both emergency state and illegal-state recovery (`default`) |
| F4 | ERROR state behavior documented | ✅ PASS | Comments in code: "Illegal state encoding → safe recovery to ALL_RED" |
| F5 | Timeout guard for wait states | ⚠️ PARTIAL | No programmable timeout counter (not required by spec — `phase_done` is external); but `phase_done` could stall indefinitely. See **Limitations** below. |

---

## Additional Checks from Skill Validation Checklist (skill SKILL.md)

| # | Check | Status | Evidence |
|---|-------|--------|----------|
| V1 | `always_comb` output block has defaults before `case` | ✅ PASS | All 6 outputs defaulted to 0 |
| V2 | Every enum state in next-state `case`; `default` exists | ✅ PASS | All 5 states + `default` covered |
| V3 | State register has reset to known state | ✅ PASS | Async active-low to `NS_GREEN` |
| V4 | All handshake outputs driven by FSM | ⚠️ N/A | No handshakes |
| V5 | Lint passes — zero latch warnings | ⚠️ NOT RUN | Structure guarantees it; tool not available |
| V6 | Formal/simulation reaches every state | ⚠️ NOT RUN | No testbench run; see **Validation Gap** |
| V7 | ERROR/safe-landing default state exists and reachable | ✅ PASS | `ALL_RED` is both emergency state and default recovery |
| V8 | Timeout counter separate if programmable wait | ⚠️ N/A | No programmable wait in spec; `phase_done` is external |
| V9 | One-hot: each constant has exactly one bit set | ✅ PASS | `00001`, `00010`, `00100`, `01000`, `10000` — verified |
| V10 | SVA `state inside {...}` assertion | ❌ MISSING | No SVA assertions in RTL (could be added in wrapper/testbench) |

---

## Identified Issues and Limitations

### 1. No SVA Assertions (V10)
**Issue:** The RTL lacks SystemVerilog Assertions for:
- Legal state coverage: `assert property (state inside {NS_GREEN, NS_YELLOW, EW_GREEN, EW_YELLOW, ALL_RED});`
- Liveness: `assert property (emergency |-> eventually !emergency);` (if emergency must clear)
- No deadlock: `assert property (state != ALL_RED |-> eventually state == ALL_RED || phase_done);`

**Impact:** Formal verification cannot automatically prove safety properties.
**Fix:** Add SVA module or bind file for assertions.

### 2. No Timeout on `phase_done` (F5 Partial)
**Issue:** If `phase_done` never asserts (external timer failure), FSM stalls in current state indefinitely.
**Spec says:** "phase_done is supplied by an external timer" — no timeout required by spec.
**Risk:** Silent hang in hardware if timer fails.
**Mitigation:** Could add separate timeout counter (Pattern 3 from skill) if required by safety case.

### 3. Emergency Pulse Width Not Specified
**Issue:** If `emergency` is a single-cycle pulse, FSM enters ALL_RED for exactly one cycle then returns to NS_GREEN.
**Spec says:** "While emergency remains asserted, stay in ALL_RED" — implies level-sensitive, not edge.
**Current behavior:** Correct for level-sensitive; if pulse, brief ALL_RED flash.
**Clarification needed:** Should emergency have minimum pulse width?

### 4. No Simulation/Testbench Run (V6)
**Issue:** State coverage not verified by simulation in this environment.
**Fix:** Create self-checking testbench (following `examples/tb_memctl_fsm.sv` pattern) and run with iverilog.

### 5. No Synthesis/Lint Run (V5, L4)
**Issue:** Cannot confirm zero latch warnings from synthesis tool.
**Fix:** Run `make verify` with iverilog or synthesis tool when available.

---

## Anti-Pattern Check (from Skill §Anti-patterns)

| Anti-pattern | Status | Evidence |
|--------------|--------|----------|
| Single `always_ff` for everything | ✅ AVOIDED | Three-process style used |
| No reset on state register | ✅ AVOIDED | Async reset present |
| Handshake signals from separate block | ✅ N/A | No handshakes |
| Missing `default` in next-state | ✅ AVOIDED | `default: next_state = ALL_RED;` |
| Manual encoding constants without typedef | ✅ AVOIDED | `typedef enum` with explicit one-hot values |
| Using `state` instead of `next_state` for registered outputs | ✅ N/A | Moore outputs from `state` (combinational) — correct for zero latency |

---

## Summary

| Category | Pass | Partial | Fail | N/A | Not Verified |
|----------|------|---------|------|-----|--------------|
| Reset Safety | 3 | 0 | 0 | 1 | 0 |
| Latch Inference | 3 | 0 | 0 | 0 | 1 |
| Handshake | 1 | 0 | 0 | 4 | 0 |
| Coding Style | 5 | 0 | 0 | 0 | 0 |
| Functional | 4 | 1 | 0 | 0 | 0 |
| Skill Validation | 6 | 0 | 1 | 2 | 1 |

**Overall:** ✅ **PASS** — Core FSM correctly implemented per skill guidelines.  
**Action Items:** Add SVA assertions; create and run testbench; run synthesis lint when tool available.

---

## Recommendations for Production Use

1. **Add SVA bind file** with legal-state, liveness, and no-deadlock assertions
2. **Create testbench** exercising: normal cycle, emergency entry/exit, reset recovery, illegal state injection
3. **Run `make verify`** with iverilog to confirm compile + simulation pass
4. **Add timeout counter** (separate module) if `phase_done` reliability is a concern
5. **Document emergency signal protocol** (level vs pulse, minimum width, synchronization)
6. **Consider `(* fsm_encoding = "one_hot" *)` attribute** on state register for tool hint (though explicit enum values override)