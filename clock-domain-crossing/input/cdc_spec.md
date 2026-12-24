
PROJECT: Asynchronous Interrupt and Event Synchronizer

OBJECTIVE:

Transfer a level-sensitive interrupt and a short event pulse
from a source clock domain to an independent destination
clock domain.

CLOCK DOMAINS:

Source:
- clk_src: 100 MHz

Destination:
- clk_dst: 40 MHz

The clocks are asynchronous and have no fixed phase relationship.

INPUTS:

- clk_src
- clk_dst
- arst_n: Common asynchronous active-low reset
- irq_src: Level-sensitive interrupt from source domain
- event_pulse_src: One-cycle event pulse in source domain

OUTPUTS:

- irq_dst: Synchronized interrupt level
- event_pulse_dst: One-cycle event pulse in destination domain

FUNCTIONAL REQUIREMENTS:

1. Synchronize irq_src into the destination clock domain.

2. Use a suitable CDC synchronizer for the single-bit interrupt.

3. Transfer event_pulse_src into the destination domain
   without missing an isolated event.

4. Generate exactly one destination-clock-cycle pulse
   for each accepted source event.

5. Use a toggle-based pulse synchronization approach
   where appropriate.

6. Ensure that the source event pulses are separated by
   at least four destination clock cycles.

7. Reset handling must be safe for both clock domains.

8. No raw asynchronous signal should directly drive
   destination-domain sequential logic.

DESIGN CONSTRAINTS:

- Use synthesizable SystemVerilog.
- Use independent reset synchronization for each clock domain.
- Use appropriate synchronizer attributes.
- Do not synchronize an arbitrary multi-bit binary bus
  using independent 2-FF synchronizers.
- Keep source and destination logic clearly separated.

DESIGN TARGET:

Technology-independent RTL.
No FPGA vendor or ASIC library selected.
