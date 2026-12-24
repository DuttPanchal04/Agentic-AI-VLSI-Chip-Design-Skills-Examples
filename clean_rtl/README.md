PROJECT: Programmable Timer / Counter

FUNCTIONAL REQUIREMENTS:

1. The design has an 8-bit counter.
2. RESET is synchronous and active-high.
3. When RESET is asserted, counter and DONE must clear.
4. When EN is high, the counter increments on each rising clock edge.
5. When the counter reaches LIMIT and EN is high,
   the counter returns to zero.
6. DONE must pulse high for one clock cycle when the
   terminal count is reached.
7. When SEL is high, Q displays the counter value.
8. When SEL is low, Q displays DATA.
9. Q must always have a valid combinational value.
10. Unused or redundant logic must be removed.

IMPORTANT:
The functional requirements above define the intended behaviour.
Do not preserve bugs in the original RTL just to maintain
equivalence with the flawed implementation.
