
PROJECT: Ready-Valid Handshake Assertion Verification

DESIGN:

A synchronous data producer communicates with a consumer
using a ready-valid handshake.

SIGNALS:

- clk: Clock
- rst_n: Active-low reset
- valid: Producer indicates valid data
- ready: Consumer indicates readiness
- data: 8-bit data bus

PROTOCOL REQUIREMENTS:

1. When valid=1 and ready=0, valid must remain asserted
   in the next clock cycle.

2. When valid=1 and ready=0, data must remain stable
   in the next clock cycle.

3. A transaction is accepted when valid=1 and ready=1.

4. The design must support consecutive transactions.

5. Reset must disable protocol assertions.

OBJECTIVE:

Create SVA properties to verify these protocol requirements.

Also include cover properties to demonstrate that
important handshake scenarios are reachable.
