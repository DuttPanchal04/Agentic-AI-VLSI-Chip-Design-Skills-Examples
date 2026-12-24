# 🔀 Clock Domain Crossing (CDC)

Explore a CDC requirement and review a synchronizer implementation, design notes, testbench, and simulation artifacts. CDC safety requires careful architecture and tool-based verification.

## 📁 Lab Contents

- **Input:** `cdc_spec.md` — the starter design, specification, or debug material.
- **Output:** `cdc_synchronizer.sv, cdc_design_notes.md, cdc_review.md, testbench and waveform/log artifacts` — generated or analyzed artifacts to study.

## 🧑‍💻 Beginner Walkthrough

1. Open the [input folder](./input/) and read the starter file(s) carefully.
2. Set up an AI coding agent and install the matching skill from [VLSI Agent Kit](https://github.com/KishoreDamam/VLSI-agkit).
3. Point the agent to the input files and ask it to explain the task and plan its work before making changes.
4. Let it produce the requested RTL, analysis, constraints, testbench, or flow script in a separate output area.
5. Read the [output folder](./output/) and compare its artifacts with the original requirements.
6. Independently validate the result using the appropriate simulation, formal, lint, synthesis, STA, CDC, DFT, or vendor tool. Adapt commands and paths to your environment.

## 🔍 What to Focus On

Read cdc_spec.md first. Use an agent with the CDC skill to propose the architecture and RTL, then review its explanation and testbench. Run simulation and CDC analysis with appropriate tools; ordinary simulation alone cannot prove metastability safety.

## ⚠️ Learning Lab Disclaimer

This is a hands-on learning example. AI-generated design/code and reports require engineering review and tool-based validation. Results can vary with agent, skill version, toolchain, constraints, and target technology.

## 🙌 Credits

Skill guidance and source kit: [Kishore Damam — VLSI Agent Kit](https://github.com/KishoreDamam/VLSI-agkit). Related AI coding-agent resources: [free-fcc-claude](https://github.com/free-fcc-claude).
