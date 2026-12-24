# Vivado Tcl Synthesis Flow Review

Review of `output/run_vivado.tcl` for correctness, reproducibility, and best practices.

---

## ✅ Correctness

| Check | Status | Notes |
|-------|--------|-------|
| RTL file path | ✅ Correct | `../input/led_counter.v` relative to script location |
| Top module name | ✅ Correct | Matches `module led_counter` in RTL |
| Target part | ✅ Correct | `xc7a35tcpg236-1` (Artix-7, 35K LUTs, CPG236 pkg, -1 speed) |
| Synthesis command | ✅ Correct | `synth_design -top led_counter -part xc7a35tcpg236-1` |
| Utilization report | ✅ Correct | Written to `utilization_report.rpt` |
| Checkpoint output | ✅ Correct | Written to `led_counter_synth.dcp` |

### Verified Against RTL
- **Module name**: `led_counter` ✓
- **Ports**: `clk` (input), `rst` (input), `count[3:0]` (output) ✓
- **No parameters/generics** → no `-generic` or `-param` needed ✓
- **Single file, no includes** → single `read_verilog` sufficient ✓

---

## ✅ Reproducibility

| Aspect | Assessment |
|--------|------------|
| **No GUI dependency** | ✅ Pure Tcl, runs with `vivado -mode batch -source run_vivado.tcl` |
| **Deterministic** | ✅ No interactive steps; same inputs → same outputs |
| **Version control friendly** | ✅ Single script + RTL = complete build recipe |
| **Clean rebuild** | ✅ Delete `*.dcp`, `*.rpt`, `*.log`, `*.jou` → re-run from scratch |
| **Vivado version pin** | ⚠️ Not enforced in script (see recommendation below) |

---

## ⚠️ Issues & Recommendations

### 1. Missing Vivado Version Check (Recommended)
**Issue**: Script does not verify Vivado version. Different versions may produce different synthesis results.

**Fix**: Add version check at top:
```tcl
set required_version "2024.2"
set current_version [version -short]
if {$current_version ne $required_version} {
    puts "WARNING: Expected Vivado $required_version, found $current_version"
}
```

### 2. No Explicit Working Directory Handling
**Issue**: Relative paths (`../input/...`) assume script runs from `output/` directory.

**Fix**: Use `file dirname [info script]` to anchor paths:
```tcl
set script_dir [file dirname [info script]]
set rtl_file [file join $script_dir "../input/led_counter.v"]
```

### 3. No Error Handling / Early Exit
**Issue**: If `read_verilog` fails (syntax error, missing file), script continues and fails later with confusing messages.

**Fix**: Check return status or catch errors:
```tcl
if {[catch {read_verilog $rtl_file} msg]} {
    puts "ERROR: Failed to read RTL: $msg"
    exit 1
}
```

### 4. No Synthesis Strategy / Options
**Issue**: Uses default synthesis strategy. For reproducible CI, explicit strategy is better.

**Fix**: Add `-mode` or strategy control:
```tcl
# Example: synth_design -top $top_module -part $part -mode out_of_context
# Or set strategy: set_property STEPS.SYNTH_DESIGN.ARGS.MORE {-rtl_skip_ip} [get_runs synth_1]
```
Note: Non-project mode has fewer strategy knobs; defaults are usually fine for simple designs.

### 5. Utilization Report Format
**Issue**: Default text report is human-readable but not machine-parseable.

**Fix**: Add `-format csv` for CI parsing:
```tcl
report_utilization -file utilization_report.rpt -format csv
```

### 6. No Log/Jou File Management
**Issue**: Vivado creates `vivado.log` and `vivado.jou` in current directory by default.

**Fix**: Explicitly set log location:
```tcl
set_param log.file [file join $script_dir "vivado_synth.log"]
set_param journal.file [file join $script_dir "vivado_synth.jou"]
```

### 7. Missing `reset_run` / Clean State
**Issue**: If re-running in same Vivado session (e.g., `vivado -mode tcl`), prior design state persists.

**Fix**: Not critical for batch mode (fresh process each run), but good practice:
```tcl
# At start: close any open design
if {[get_files -quiet] ne ""} { close_project }
```

---

## 📋 Anti-Pattern Check (from vivado-flow skill)

| Anti-Pattern | Status |
|--------------|--------|
| GUI clicks not in Tcl | ✅ Avoided — pure script |
| Async reset on Xilinx flops | ⚠️ RTL uses async reset (`if (rst)`) — synthesis will map to FDCE with async clear; synchronous reset preferred for timing |
| Hand-instantiated primitives | ✅ Avoided — clean RTL, inference used |
| MARK_DEBUG left in | ✅ None in script |
| Ignoring fit failures | N/A — design is tiny |

**Note on RTL reset style**: The RTL uses asynchronous reset (`always @(posedge clk) if (rst)`). On Xilinx 7-series, this maps to FDCE (async clear). For timing closure on larger designs, synchronous reset (`if (!rst_n)` inside clock edge) is preferred. However, **do not modify the original RTL** per requirements.

---

## ✅ Summary

| Criterion | Pass/Fail |
|-----------|-----------|
| **Functional correctness** | ✅ PASS |
| **Reproducibility** | ✅ PASS |
| **Minimal scope (synthesis only)** | ✅ PASS |
| **No RTL modification** | ✅ PASS |
| **Production-hardened** | ⚠️ CONDITIONAL — add version check, error handling, path anchoring for CI use |

---

## Suggested Hardened Version (for CI)

```tcl
# Vivado version check
set required_version "2024.2"
if {[version -short] ne $required_version} {
    puts "ERROR: Vivado $required_version required, found [version -short]"
    exit 1
}

# Anchor paths to script location
set script_dir [file dirname [info script]]
set rtl_file [file join $script_dir "../input/led_counter.v"]

# Log management
set_param log.file [file join $script_dir "vivado_synth.log"]
set_param journal.file [file join $script_dir "vivado_synth.jou"]

# Clean slate
if {[get_files -quiet] ne ""} { close_project }

# Read RTL with error handling
if {[catch {read_verilog $rtl_file} msg]} {
    puts "ERROR: read_verilog failed: $msg"
    exit 1
}

# ... rest of flow ...
```