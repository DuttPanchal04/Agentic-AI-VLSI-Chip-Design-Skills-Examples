Create a basic AXI4-Lite transaction item and write sequence.

Transaction fields:
- addr: 32-bit address
- data: 32-bit write data
- we: 1-bit operation selector (1 = write, 0 = read)

Constraints:
- Address must be 4-byte aligned.
- Address must be within 0x0000 to 0x00FC.
- Support both read and write transactions.

Sequence requirements:
- Generate 5 write transactions.
- Generate 5 read transactions.
- Check the randomize() return value.
- Print each generated transaction.

Do not create a driver, monitor, scoreboard, agent, or environment.
