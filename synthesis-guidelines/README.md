# ⚙️ Synthesis Guidelines

Review synthesis-unfriendly RTL, generate an alternative, and compare coding and implementation considerations.

## 📁 Lab Contents
- **Input:** `alu_bad.sv` — starter design, specification, or report.
- **Output:** `alu_optimized.sv, comparison.md, synthesis_review.md` — artifacts to study.

## 🧑‍💻 Beginner Walkthrough
1. Read the input files and understand the task before prompting an agent.
2. Set up an AI coding agent and install the matching skill from [VLSI Agent Kit](https://github.com/KishoreDamam/VLSI-agkit).
3. Ask the agent to explain requirements and plan its approach first.
4. Point it to the lab inputs and have it produce or analyze files separately from originals.
5. Review outputs and compare them with the specification.
6. Independently validate using relevant EDA tools; adapt commands and paths to your setup.

## 🔍 What to Focus On
Ask the synthesis skill to identify RTL issues and propose an alternative. Check equivalence, then synthesize both with the same tool, constraints, and target before comparing.

## ⚠️ Learning Lab Disclaimer
These are practice examples, not production-ready IP or signoff collateral. AI output requires engineering review and tool-based validation; results vary with skill/tool versions and project setup.

## 🙌 Credits
Skill source: [Kishore Damam — VLSI Agent Kit](https://github.com/KishoreDamam/VLSI-agkit). Related learning resources: [free-fcc-claude](https://github.com/alishahryar1/free-claude-code).
