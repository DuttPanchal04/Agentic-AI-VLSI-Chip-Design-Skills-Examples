# 🤖 Agentic AI for VLSI — Skills Examples & Hands-On Practice

> A practical learning repository documenting my experiments with AI agent skills for real-world VLSI and semiconductor design workflows.

This repo contains small, focused labs where I explored skills from **VLSI Agent Kit by Kishore Damam** using an AI coding agent. Each lab shows the inputs I provided, the generated or analyzed artifacts, and the output reports/code produced during practice.

The goal isn't to blindly trust AI-generated design work. It's to learn how a domain-aware agent can assist engineers—and how to review, validate, and improve its results.

## 🧭 Explore the Labs

| Skill | What you'll learn | Lab |
|---|---|---|
| 🧹 Clean RTL | Review messy RTL, identify risks, and produce cleaner coding | [clean_rtl](./clean_rtl/) |
| 🔀 Clock Domain Crossing | Explore CDC requirements, synchronizer RTL, and review/simulation artifacts | [clock-domain-crossing](./clock-domain-crossing/) |
| 🧪 DFT Patterns | Make RTL more test-friendly and understand scan/DFT considerations | [dft-patterns](./dft-patterns/) |
| 📐 Formal Verification | Add and understand assertions for protocol/design properties | [formal-verification](./formal-verification/) |
| 🚦 FSM Design | Design and review a finite-state machine from a specification | [fsm-design](./fsm-design/) |
| 🔋 Low-Power Design | Examine RTL-level power optimization ideas and trade-offs | [low-power-design](./low-power-design/) |
| 🧰 Quartus Flow | Explore FPGA compile/synthesis flow automation with Quartus | [quartus-flow](./quartus-flow/) |
| ⏱️ Static Timing Analysis | Read timing reports and understand timing bottlenecks | [sta](./sta/) |
| ⚙️ Synthesis Guidelines | Improve synthesis-aware RTL and compare design choices | [synthesis-guidelines](./synthesis-guidelines/) |
| 🧩 SystemVerilog Coding | Generate/review SystemVerilog from a design specification | [systemverilog-coding](./systemverilog-coding/) |
| 📋 Timing Constraints | Build and review timing constraints from requirements | [timing-constraints](./timing-constraints/) |
| 🧠 UVM Coding | Explore UVM transaction and sequence generation from specs | [uvm-coding](./uvm-coding/) |
| 🧬 Vivado Flow | Run and inspect FPGA synthesis flow artifacts | [vivado-flow](./vivado-flow/) |
| 🌊 Waveform Debugging | Diagnose a buggy RTL example using simulation logs/waveforms | [waveform-debugging](./waveform-debugging/) |

## 🚀 Beginner Quick Start

### 1. Clone the repository
```bash
git clone https://github.com/DuttPanchal04/Agentic-AI-VLSI-Chip-Design-Skills-Examples.git
cd Agentic-AI-VLSI-Chip-Design-Skills-Examples
```

### 2. Choose a skill lab
Start with **clean_rtl** or **fsm-design** if you're new. Each skill folder has its own README explaining the task, inputs, outputs, and a suggested walkthrough.

### 3. Review the input
Open the `input/` folder (where present). It contains the starter RTL, specification, timing report, or debug material that defines the task.

### 4. Reproduce the agent workflow
Install and configure an AI coding agent you use (for example, Claude Code), then install the relevant skill from the upstream kit. Give the agent the task/spec and point it to the input files. Adapt the exact prompt and commands to your setup and installed tools.

### 5. Inspect the output
Compare the generated RTL, constraints, analysis notes, review reports, and simulation/synthesis artifacts in `output/` (or the lab's top-level files). Treat AI output as a proposal—not signoff.

### 6. Validate independently
Where applicable, run simulation, lint, formal checks, synthesis, or vendor EDA tools yourself. Results depend on tool versions, configuration, libraries, and target device. A report or generated file alone does not prove correctness.

## 🗂️ Typical Lab Layout

- `input/` — original RTL, design specification, timing report, or debugging context.
- `output/` — agent-produced RTL, explanations, reviews, constraints, and supporting artifacts.
- Lab-level files — scripts, testbenches, waveforms, and run outputs may live alongside these folders.

Some labs have a different structure; check their README before running anything.

## ⚠️ Important Notes

- These are **personal learning and practice examples**, not production-ready IP or signoff collateral.
- AI-generated results can contain errors, omissions, or incorrect assumptions. Review them critically.
- Tool-dependent labs may require licensed vendor software or a compatible simulator/synthesis tool.
- Existing generated binaries and reports are included as practice artifacts; they are not guaranteed to reproduce identically on every machine.
- The skill definitions and upstream kit belong to their original author. This repository documents my hands-on use and learning.

## 🙌 Credits & Acknowledgements

- **[Kishore Damam — VLSI Agent Kit](https://github.com/KishoreDamam/VLSI-agkit)** for the VLSI-focused agent skills, workflows, and domain guidance.
- **[free-fcc-claude](https://github.com/free-fcc-claude)** for related Claude/AI coding-agent learning resources and inspiration.

Created and maintained by **[Dutt Panchal](https://github.com/DuttPanchal04)** as a hands-on learning and experimentation repository.
