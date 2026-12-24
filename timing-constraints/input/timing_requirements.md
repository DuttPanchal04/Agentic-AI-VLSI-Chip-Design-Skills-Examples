
DESIGN: data_pipeline

TARGET: Generic ASIC

CLOCK:
- Clock port: clk
- Clock period: 10 ns
- Clock frequency: 100 MHz
- Clock uncertainty: 0.2 ns

INPUT TIMING:
- Maximum input delay: 2 ns
- Minimum input delay: 0.5 ns

OUTPUT TIMING:
- Maximum output delay: 2 ns
- Minimum output delay: 0.5 ns

ELECTRICAL CONSTRAINTS:
- Input transition: 0.1 ns
- Output load: 0.05 pF

RESET:
- rst_n is an asynchronous active-low reset.
- Treat reset appropriately in the timing constraints.

ASSUMPTIONS:
- All functional inputs and outputs are synchronous
  to clk.
- No generated clocks exist.
- No multicycle or false-path exceptions are specified.
- Use generic ASIC SDC syntax.
