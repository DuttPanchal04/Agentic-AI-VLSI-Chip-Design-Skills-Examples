# 🔋 Low-Power Design

Explore RTL-level optimization ideas for a multiplier and understand potential switching/power trade-offs through an agent-generated review.

## 📁 Lab Contents

- **Input:** `multiplier.v` — the starter design, specification, or debug material.
- **Output:** `multiplier_optimized.v, optimization_review.md, power_analysis.md` — generated or analyzed artifacts to study.

## 🧑‍💻 Beginner Walkthrough

1. Open the [input folder](./input/) and read the starter file(s) carefully.
2. Set up an AI coding agent and install the matching skill from [VLSI Agent Kit](https://github.com/KishoreDamam/VLSI-agkit).
3. Point the agent to the input files and ask it to explain the task and plan its work before making changes.
4. Let it produce the requested RTL, analysis, constraints, testbench, or flow script in a separate output area.
5. Read the [output folder](./output/) and compare its artifacts with the original requirements.
6. Independently validate the result using the appropriate simulation, formal, lint, synthesis, STA, CDC, DFT, or vendor tool. Adapt commands and paths to your environment.

## 🔍 What to Focus On

Inspect the original multiplier. Ask an agent with the low-power skill to identify switching-related opportunities and propose an alternative. Compare functionality and trade-offs; power claims require realistic activity, constraints, libraries, and power-analysis tools.

## ⚠️ Learning Lab Disclaimer

This is a hands-on learning example. AI-generated design/code and reports require engineering review and tool-based validation. Results can vary with agent, skill version, toolchain, constraints, and target technology.

## 🙌 Credits

Skill guidance and source kit: [Kishore Damam — VLSI Agent Kit](https://github.com/KishoreDamam/VLSI-agkit). Related AI coding-agent resources: [free-fcc-claude](https://github.com/free-fcc-claude).
