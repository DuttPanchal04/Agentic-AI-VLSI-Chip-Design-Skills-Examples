// traffic_controller_fsm.sv — Two-Road Traffic Light Controller with Emergency Override
//
// Three-process FSM design:
//   Process 1: Sequential state register (active-low async reset)
//   Process 2: Combinational next-state logic
//   Process 3: Combinational Moore output logic
//
// State encoding: one-hot (5 states) — suitable for FPGA targets, no decode latency
// All outputs assigned in defaults section — zero latch inference
// Emergency has priority over phase_done
// Safe default state (ALL_RED) on illegal encoding

`timescale 1ns/1ps

module traffic_controller_fsm (
    input  logic        clk,         // System clock
    input  logic        rst_n,       // Active-low asynchronous reset
    input  logic        phase_done,  // Current phase duration completed
    input  logic        emergency,   // Emergency vehicle detected
    output logic        ns_red,      // North-South red light
    output logic        ns_yellow,   // North-South yellow light
    output logic        ns_green,    // North-South green light
    output logic        ew_red,      // East-West red light
    output logic        ew_yellow,   // East-West yellow light
    output logic        ew_green     // East-West green light
);

    // -----------------------------------------------------------------------
    // State encoding — one-hot, 5 states
    // Explicit bit-vector constants; matched via enum label in case statements.
    // One-hot chosen because:
    //   - ≤32 states (5 states), FPGA-friendly
    //   - No decode stage on critical path (state bit directly selects transition)
    //   - Easy to read in waveform (exactly one bit set)
    // -----------------------------------------------------------------------
    typedef enum logic [4:0] {
        NS_GREEN   = 5'b00001,  // North-South green, East-West red
        NS_YELLOW  = 5'b00010,  // North-South yellow, East-West red
        EW_GREEN   = 5'b00100,  // East-West green, North-South red
        EW_YELLOW  = 5'b01000,  // East-West yellow, North-South red
        ALL_RED    = 5'b10000   // Emergency: both roads red
    } state_t;

    state_t state, next_state;

    // -----------------------------------------------------------------------
    // Process 1: State register — async active-low reset, synchronous update
    // Reset state: NS_GREEN (spec requirement: after reset, NS=GREEN, EW=RED)
    // -----------------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            state <= NS_GREEN;
        else
            state <= next_state;
    end

    // -----------------------------------------------------------------------
    // Process 2: Combinational next-state logic
    //
    // Priority order (highest first):
    //   1. Emergency — forces ALL_RED from any normal state
    //   2. phase_done — normal phase progression
    //   3. Hold — remain in current state
    //
    // Emergency handling:
    //   - From any normal state (NS_GREEN, NS_YELLOW, EW_GREEN, EW_YELLOW):
    //     emergency asserted → ALL_RED
    //   - In ALL_RED: stay while emergency remains asserted
    //   - Emergency deasserted in ALL_RED → NS_GREEN (spec requirement)
    //
    // Normal transitions (phase_done asserted, emergency not asserted):
    //   NS_GREEN  → NS_YELLOW
    //   NS_YELLOW → EW_GREEN
    //   EW_GREEN  → EW_YELLOW
    //   EW_YELLOW → NS_GREEN
    // -----------------------------------------------------------------------
    always_comb begin
        // Default: hold current state
        next_state = state;

        unique case (state)
            NS_GREEN: begin
                if (emergency)
                    next_state = ALL_RED;           // Emergency priority
                else if (phase_done)
                    next_state = NS_YELLOW;         // Normal progression
            end

            NS_YELLOW: begin
                if (emergency)
                    next_state = ALL_RED;           // Emergency priority
                else if (phase_done)
                    next_state = EW_GREEN;          // Normal progression
            end

            EW_GREEN: begin
                if (emergency)
                    next_state = ALL_RED;           // Emergency priority
                else if (phase_done)
                    next_state = EW_YELLOW;         // Normal progression
            end

            EW_YELLOW: begin
                if (emergency)
                    next_state = ALL_RED;           // Emergency priority
                else if (phase_done)
                    next_state = NS_GREEN;          // Normal progression (cycle complete)
            end

            ALL_RED: begin
                if (!emergency)
                    next_state = NS_GREEN;          // Emergency cleared → resume at NS_GREEN
                // else stay in ALL_RED (emergency still asserted)
            end

            default: begin
                // Illegal state encoding → safe recovery to ALL_RED
                // ALL_RED is safest (both roads red) and matches emergency behavior
                next_state = ALL_RED;
            end
        endcase
    end

    // -----------------------------------------------------------------------
    // Process 3: Combinational Moore output logic
    //
    // All outputs assigned in defaults section first, then overridden per state.
    // This guarantees zero latches regardless of which state is active.
    // Moore machine: outputs depend only on current state (not inputs).
    // -----------------------------------------------------------------------
    always_comb begin
        // Default assignments — all lights off (safe default)
        ns_red    = 1'b0;
        ns_yellow = 1'b0;
        ns_green  = 1'b0;
        ew_red    = 1'b0;
        ew_yellow = 1'b0;
        ew_green  = 1'b0;

        case (state)
            NS_GREEN: begin
                ns_green = 1'b1;   // NS gets green
                ew_red   = 1'b1;   // EW gets red
            end

            NS_YELLOW: begin
                ns_yellow = 1'b1;  // NS gets yellow
                ew_red    = 1'b1;  // EW gets red
            end

            EW_GREEN: begin
                ew_green = 1'b1;   // EW gets green
                ns_red   = 1'b1;   // NS gets red
            end

            EW_YELLOW: begin
                ew_yellow = 1'b1;  // EW gets yellow
                ns_red    = 1'b1;  // NS gets red
            end

            ALL_RED: begin
                ns_red = 1'b1;     // Both roads red
                ew_red = 1'b1;
            end

            default: begin
                // Illegal state → safe ALL_RED (both roads red)
                // Defaults already applied above
            end
        endcase
    end

endmodule