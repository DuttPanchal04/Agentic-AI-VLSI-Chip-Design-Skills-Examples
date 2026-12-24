# Quartus Tcl Flow Explanation

This document explains the major Tcl commands used in `run_quartus.tcl` for the `led_counter` project targeting the Cyclone V device `5CSEMA5F31C6`.

---

## Package Loading

```tcl
package require ::quartus::project
package require ::quartus::flow
package require ::quartus::report
```

**Purpose**: Load the Quartus Tcl API packages needed for project management (`::quartus::project`), compilation flow control (`::quartus::flow`), and report extraction (`::quartus::report`). These packages expose the Quartus command-line Tcl interface.

---

## Project Creation

```tcl
project_new $PROJECT_NAME -overwrite -family "Cyclone V"
```

**Purpose**: Creates a new Quartus project file (`.qpf`) and project settings file (`.qsf`).

- **`project_new`**: Initializes a new project with the given name.
- **`-overwrite`**: Allows overwriting an existing project with the same name (essential for reproducible CI builds).
- **`-family "Cyclone V"`**: Sets the target device family. This pre-selects family-specific libraries and optimizations.

**Why it matters**: Without a project, Quartus has no context for assignments, compilation, or reporting. The `-overwrite` flag ensures the script is idempotent — running it twice produces the same result.

---

## Device Assignment

```tcl
set_global_assignment -name DEVICE $DEVICE
```

**Purpose**: Assigns the exact target FPGA device: `5CSEMA5F31C6` (Cyclone V SE, 85K LEs, M10K memory, 6 fractional PLLs, 31 DSP blocks, U484 package, -6 speed grade).

**Why it matters**:
- Determines available resources (ALMs, M10K blocks, DSP blocks, I/Os, PLLs).
- Drives timing models, power models, and placement constraints.
- The exact device (not just family) must be specified for accurate timing analysis and bitstream generation.

---

## Top-Level Entity Assignment

```tcl
set_global_assignment -name TOP_LEVEL_ENTITY $TOP_ENTITY
```

**Purpose**: Tells Quartus which module in the source files is the top-level design entry point (`led_counter`).

**Why it matters**: Quartus needs to know the design hierarchy root. Without this, it cannot determine which module to synthesize, place, and route. If multiple top-level candidates exist, Quartus will error or pick the wrong one.

---

## Source File Assignment

```tcl
set_global_assignment -name VERILOG_FILE $RTL_FILE
```

**Purpose**: Adds the Verilog source file (`../input/led_counter.v`) to the project compilation list.

**Why it matters**: Quartus only compiles files explicitly listed in the project. This is the equivalent of "Add Files" in the GUI. Multiple files can be added by calling this command repeatedly or using a glob pattern (though explicit listing is preferred for reproducibility).

---

## Compilation Flow Execution

```tcl
execute_flow -compile
```

**Purpose**: Runs the full Quartus compilation flow in sequence:

1. **Analysis & Synthesis** — Parses RTL, elaborates hierarchy, performs technology mapping to Cyclone V primitives (LUTs, registers, M10K, DSP).
2. **Fitter (Place & Route)** — Places logic into ALMs, routes interconnects, assigns I/Os, balances timing.
3. **Assembler** — Generates the `.sof` (SRAM Object File) for device programming.
4. **Timing Analyzer** — Runs TimeQuest STA against default constraints (or SDC if provided).

**Why it matters**: This single command replaces multiple manual GUI steps. It ensures the complete flow runs with consistent settings. In CI, this is the gate — if it fails, the design has issues.

---

## Report Extraction

```tcl
load_report
write_report_panel -file "$REPORT_DIR/utilization.rpt" "Fitter||Resource Section"
write_report_panel -file "$REPORT_DIR/summary.rpt" "Fitter||Summary"
write_report_panel -file "$REPORT_DIR/timing.rpt" "Timing Analyzer||*"
write_report_panel -file "$REPORT_DIR/synthesis.rpt" "Analysis & Synthesis||*"
```

**Purpose**: Extracts human-readable and machine-parseable reports from the compiled database.

| Report | Panel Path | Contents |
|--------|------------|----------|
| **Utilization** | `Fitter||Resource Section` | ALM count, register count, M10K blocks, DSP blocks, I/O usage, PLL usage |
| **Summary** | `Fitter||Summary` | High-level flow status, total logic elements, critical path slack |
| **Timing** | `Timing Analyzer||*` | Setup/hold slack per clock domain, worst-case paths, recovery/removal |
| **Synthesis** | `Analysis & Synthesis||*` | Inferred resources, synthesis warnings, hierarchy, resource estimation |

**Why it matters**:
- **Utilization** confirms the design fits in the target device (5CSEMA5F31C6 has ~85K LEs).
- **Timing** validates that the design meets timing at the target frequency (default or SDC-constrained).
- **Synthesis** reveals inferred structures (e.g., whether counters mapped to ALMs or DSP).
- Reports are the *evidence* for design closure — without them, you only have a binary pass/fail.

---

## Project Closure

```tcl
project_close
```

**Purpose**: Closes the project, releasing file locks on `.qpf` and `.qsf`, and flushing any cached database state to disk.

**Why it matters**: 
- **Critical for reproducibility**: Without `project_close`, the project remains "open" in Quartus's internal state. Subsequent runs (even from a clean directory) can fail with cryptic "project locked" or "database version mismatch" errors.
- Ensures all report files are fully written and closed.
- Best practice: Always pair `project_new` with `project_close` — treat them as open/close brackets.

---

## Running the Script

From the `output/` directory (or project root):

```bash
quartus_sh -t run_quartus.tcl
```

Or using the full compilation flow wrapper (alternative to `execute_flow -compile`):

```bash
quartus_sh --flow compile led_counter.qpf
```

**Expected outputs in `reports/`**:
- `utilization.rpt` — Resource usage summary
- `summary.rpt` — Fitter summary
- `timing.rpt` — TimeQuest STA results
- `synthesis.rpt` — Synthesis log and inferred resources

---

## Device-Specific Notes for 5CSEMA5F31C6

| Resource | Available |
|----------|-----------|
| Logic Elements (LEs) | ~85,000 |
| ALMs (Adaptive Logic Modules) | ~33,000 |
| M10K Memory Blocks | 457 (4.5 Mb total) |
| DSP Blocks (18×18) | 31 |
| PLLs | 6 (fractional) |
| User I/Os | Up to 317 |
| Package | U484 (484-pin UBGA) |
| Speed Grade | -6 (fastest) |

The `led_counter` design (4-bit counter with synchronous reset) is extremely small — it will use ~4 ALMs and 4 registers, well within capacity. The purpose of this exercise is to validate the *flow*, not stress the device.