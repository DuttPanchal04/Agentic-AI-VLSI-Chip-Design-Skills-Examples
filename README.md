# 🤖 Agentic AI for VLSI — Skills Examples & Hands-On Practice

> Practical learning labs exploring AI agent skills for real VLSI and semiconductor design workflows.

This repository documents my hands-on experiments with skills from **[VLSI Agent Kit by Kishore Damam](https://github.com/KishoreDamam/VLSI-agkit)**. Each lab includes task inputs and generated or analyzed artifacts, helping beginners learn by exploring real examples.

The goal isn't to blindly trust AI-generated design work. It's to understand how domain-aware agents can assist engineers—and how to review, validate, and improve their results.


## 🛠️ Explore Practical VLSI Chip Design Agents

Looking for complete VLSI chip-design agents with practical demonstrations? Check out **[Agentic AI VLSI Design Projects](https://github.com/DuttPanchal04/Agentic-AI-VLSI-Design-Projects)** — hands-on projects demonstrating chip-design agents using **Claude Code** and the **VLSI Agent Kit**.

## 🧭 Explore the Labs

| Skill | What you'll explore | Lab |
|---|---|---|
| 🧹 Clean RTL | RTL cleanup and coding-quality review | [clean_rtl](./clean_rtl/) |
| 🔀 CDC | Clock-domain crossing requirements and synchronizer design | [clock-domain-crossing](./clock-domain-crossing/) |
| 🧪 DFT Patterns | Testability and DFT-friendly RTL | [dft-patterns](./dft-patterns/) |
| 📐 Formal Verification | Assertions and property checking | [formal-verification](./formal-verification/) |
| 🚦 FSM Design | State machine design from specifications | [fsm-design](./fsm-design/) |
| 🔋 Low-Power Design | RTL optimization ideas and trade-offs | [low-power-design](./low-power-design/) |
| 🧰 Quartus Flow | FPGA synthesis automation | [quartus-flow](./quartus-flow/) |
| ⏱️ STA | Timing report interpretation | [sta](./sta/) |
| ⚙️ Synthesis Guidelines | Synthesis-aware RTL review | [synthesis-guidelines](./synthesis-guidelines/) |
| 🧩 SystemVerilog Coding | RTL generation from specifications | [systemverilog-coding](./systemverilog-coding/) |
| 📋 Timing Constraints | SDC generation and review | [timing-constraints](./timing-constraints/) |
| 🧠 UVM Coding | UVM transactions and sequences | [uvm-coding](./uvm-coding/) |
| 🧬 Vivado Flow | FPGA synthesis scripting and reports | [vivado-flow](./vivado-flow/) |
| 🌊 Waveform Debugging | Simulation and waveform-based debugging | [waveform-debugging](./waveform-debugging/) |

## 🚀 Beginner Quick Start

1. **Clone the repo**
   ```bash
   git clone https://github.com/DuttPanchal04/Agentic-AI-VLSI-Chip-Design-Skills-Examples.git
   cd Agentic-AI-VLSI-Chip-Design-Skills-Examples
   ```
2. **Pick a lab.** Start with [clean_rtl](./clean_rtl/) or [fsm-design](./fsm-design/). Each lab README explains the task and workflow.
3. **Understand the input.** Read the RTL, specification, timing report, or debug context in `input/` before prompting the agent.
4. **Set up the skill.** Configure an AI coding agent (such as Claude Code) and install the matching skill from [VLSI Agent Kit](https://github.com/KishoreDamam/VLSI-agkit). Exact setup commands depend on your environment.
5. **Run the workflow.** Ask the agent to clarify requirements and plan first, then work on the provided files. Keep generated work separate from original inputs.
6. **Review and validate.** Inspect `output/` artifacts and independently run relevant simulation, lint, formal, synthesis, STA, CDC, DFT, or vendor EDA checks.

## 🗂️ Typical Lab Layout
- `input/` — starter RTL, specification, timing report, or debugging material.
- `output/` — generated RTL, explanations, reviews, constraints, reports, and artifacts.
- Lab-level files — scripts, testbenches, waveforms, and run outputs may also be present.

## ⚠️ Important Notes
- These are personal learning examples, not production-ready IP or signoff collateral.
- AI-generated code and reports can contain errors or incorrect assumptions. Engineering review is essential.
- Tool-dependent labs may need licensed vendor software, libraries, device settings, or compatible simulators.
- Stored reports and binaries may not reproduce identically across machines or tool versions.

## 🙌 Credits & Acknowledgements
- **[Kishore Damam — VLSI Agent Kit](https://github.com/KishoreDamam/VLSI-agkit)** for VLSI-focused agent skills and domain guidance.
- **[free-fcc-claude](https://github.com/alishahryar1/free-claude-code)** for related Claude/AI coding-agent learning resources and inspiration.

Created and maintained by **[Dutt Panchal](https://github.com/DuttPanchal04)**.
