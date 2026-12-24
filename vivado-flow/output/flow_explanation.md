# Vivado Non-Project Mode Synthesis Flow Explanation

This document explains the purpose of each major Tcl command in `run_vivado.tcl`.

---

## Command Reference

### `read_verilog <file>`
**Purpose**: Parses and elaborates Verilog/SystemVerilog source files into Vivado's in-memory design database.

**What it does**:
- Reads the specified `.v` or `.sv` file(s)
- Performs syntax checking and elaboration
- Builds the design hierarchy (modules, instances, ports, parameters)
- Creates the initial unmapped netlist in memory

**Why it's needed**: In non-project mode, there is no project file tracking sources. `read_verilog` is the explicit command to load RTL into the tool's memory. Multiple calls can be used for multiple files.

---

### `set_property top <module> [current_fileset]`
**Purpose**: Explicitly declares which module in the elaborated hierarchy is the top-level design.

**What it does**:
- Marks the specified module as the top of the design hierarchy
- All synthesis/implementation steps operate on this module and its sub-hierarchy

**Why it's needed**: While `read_verilog` often infers the top module (the one not instantiated elsewhere), explicitly setting it removes ambiguity—especially when the RTL contains multiple modules or testbench code.

---

### `synth_design -top <module> -part <part>`
**Purpose**: Performs logic synthesis targeting a specific Xilinx FPGA device.

**What it does**:
1. **Elaboration**: Flattens hierarchy (controlled by `-flatten_hierarchy`), resolves parameters/generics
2. **Logic optimization**: Constant propagation, dead-code elimination, Boolean minimization
3. **Technology mapping**: Maps optimized logic to device primitives:
   - LUTs (Lookup Tables) for combinatorial logic
   - Flip-flops (FDRE, FDCE, etc.) for sequential logic
   - BRAM for inferred memories
   - DSP48 for arithmetic
   - IOB for I/O buffers
4. **Physical synthesis (light)**: Basic retiming/replication for timing

**Key options used**:
- `-top led_counter`: Synthesize this module as the top level
- `-part xc7a35tcpg236-1`: Target Artix-7, 35K logic cells, CPG236 package, speed grade -1

**Output**: A synthesized netlist in memory, annotated with device primitives and placement-ready.

---

### `report_utilization -file <report.rpt>`
**Purpose**: Generates a human-readable resource utilization summary after synthesis.

**What the report tells us**:

| Section | What it Shows | Why It Matters |
|---------|---------------|----------------|
| **Slice Logic** | LUTs, LUTRAM, SRL, Registers (FFs) | Primary logic capacity; determines if design fits |
| **Memory** | Block RAM (36Kb/18Kb), URAM | Memory resource usage; BRAM is limited |
| **DSP** | DSP48E1 slices | Arithmetic capacity; critical for DSP-heavy designs |
| **Clock/IO** | BUFG, BUFH, IOB, MMCM/PLL | Clocking and I/O resource usage |
| **Utilization %** | Used / Available / % | Quick fit check; >70-80% may cause routing congestion |

**For `led_counter` (4-bit counter)**:
- Expected: ~4 LUTs (for 4-bit adder), 4 FFs (registers), 0 BRAM, 0 DSP
- Utilization will be << 1% on xc7a35t (which has ~20,800 LUTs, ~41,600 FFs)

**Use cases**:
- Verify the design fits in the target device
- Track resource trends across iterations
- Identify unexpected inference (e.g., accidental BRAM/DSP usage)
- Baseline for post-implementation comparison

---

### `write_checkpoint -force <design.dcp>`
**Purpose**: Saves the complete in-memory design state to a binary checkpoint file (`.dcp`).

**What it captures**:
- Synthesized netlist (primitives, connectivity)
- All constraints (timing, physical, I/O)
- All properties (attributes, `MARK_DEBUG`, `DONT_TOUCH`, etc.)
- Design hierarchy and naming

**Why it's needed**:
- **Reproducibility**: Checkpoint = exact synthesis result; no re-synthesis needed for implementation
- **Incremental flow**: Load with `open_checkpoint` → run `opt_design`, `place_design`, `route_design`
- **Archival**: Single file contains everything to resume implementation
- **Team handoff**: Share synthesized design without sharing RTL

**The `-force` flag**: Overwrites existing file without prompting (required for scripted/non-interactive runs).

---

## Non-Project Mode vs Project Mode

| Aspect | Non-Project Mode (this flow) | Project Mode |
|--------|------------------------------|--------------|
| **State** | In-memory only, explicit commands | Persistent `.xpr` project file |
| **Reproducibility** | High — script is the single source of truth | Medium — GUI actions may not be captured |
| **CI/CD** | Ideal — single Tcl script runs headless | Possible but heavier |
| **Incremental** | Manual via checkpoints | Automatic via runs infrastructure |
| **Use case** | Automation, regression, release builds | Interactive development, IP integration |

This flow uses non-project mode because the requirement is a **minimal, reproducible synthesis script** suitable for version control and automation.

---

## Flow Summary

```
read_verilog     →  Elaborate RTL into memory
set_property top →  Define top module explicitly
synth_design     →  Synthesize to target device primitives
report_utilization →  Capture resource usage (text report)
write_checkpoint →  Save synthesized design for later implementation
```