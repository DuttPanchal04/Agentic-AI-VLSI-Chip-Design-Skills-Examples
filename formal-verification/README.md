# 📐 Formal Verification

Translate handshake behavior into assertions and explanatory material, then review properties against a design specification.

## 📁 Lab Contents

- **Input:** `handshake_spec.md` — the starter design, specification, or debug material.
- **Output:** `handshake_assertions.sv, assertion_explanation.md, formal_review.md` — generated or analyzed artifacts to study.

## 🧑‍💻 Beginner Walkthrough

1. Open the [input folder](./input/) and read the starter file(s) carefully.
2. Set up an AI coding agent and install the matching skill from [VLSI Agent Kit](https://github.com/KishoreDamam/VLSI-agkit).
3. Point the agent to the input files and ask it to explain the task and plan its work before making changes.
4. Let it produce the requested RTL, analysis, constraints, testbench, or flow script in a separate output area.
5. Read the [output folder](./output/) and compare its artifacts with the original requirements.
6. Independently validate the result using the appropriate simulation, formal, lint, synthesis, STA, CDC, DFT, or vendor tool. Adapt commands and paths to your environment.

## 🔍 What to Focus On

Read the handshake specification. Ask an agent with the formal-verification skill to derive properties and explain assumptions, reset behavior, and corner cases. Run the properties in a supported formal tool; generated assertions are not proof until checked.

## ⚠️ Learning Lab Disclaimer

This is a hands-on learning example. AI-generated design/code and reports require engineering review and tool-based validation. Results can vary with agent, skill version, toolchain, constraints, and target technology.

## 🙌 Credits

Skill guidance and source kit: [Kishore Damam — VLSI Agent Kit](https://github.com/KishoreDamam/VLSI-agkit). Related AI coding-agent resources: [free-fcc-claude](https://github.com/free-fcc-claude).
