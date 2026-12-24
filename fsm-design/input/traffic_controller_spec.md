
PROJECT: Two-Road Traffic Light Controller with Emergency Override

DESIGN OVERVIEW:

Design an FSM-based traffic-light controller for a
two-road intersection.

Roads:
1. North-South (NS)
2. East-West (EW)

INPUTS:

- clk: System clock
- rst_n: Active-low asynchronous reset
- phase_done: Indicates that the current traffic-light
  duration has completed.
- emergency: Emergency vehicle detection signal.

OUTPUTS:

North-South:
- ns_red
- ns_yellow
- ns_green

East-West:
- ew_red
- ew_yellow
- ew_green

REQUIRED FSM BEHAVIOUR:

1. After reset, North-South must be GREEN and
   East-West must be RED.

2. When phase_done is asserted:
   - NS_GREEN transitions to NS_YELLOW.
   - NS_YELLOW transitions to EW_GREEN.
   - EW_GREEN transitions to EW_YELLOW.
   - EW_YELLOW transitions to NS_GREEN.

3. Emergency handling:
   - Emergency has priority over normal phase transitions.
   - From any normal state, emergency must transition
     the FSM to ALL_RED.
   - While emergency remains asserted, stay in ALL_RED.
   - When emergency is deasserted, return to NS_GREEN.

4. ALL_RED:
   - Both roads must display RED.
   - No road may display GREEN or YELLOW.

DESIGN CONSTRAINTS:

- Use an FSM-based implementation.
- Use active-low asynchronous reset.
- Use Moore-style outputs.
- State transitions must be synchronous to clk.
- Include a safe default/recovery state.
- No timer or clock-divider implementation is required.
- phase_done is supplied by an external timer.

DESIGN TARGET:

No specific FPGA or ASIC target is selected.
Choose and explain a suitable state encoding.

IMPORTANT:

Emergency must have priority over phase_done.
Only one road may have GREEN or YELLOW at a time.
Both roads must be RED during emergency.
