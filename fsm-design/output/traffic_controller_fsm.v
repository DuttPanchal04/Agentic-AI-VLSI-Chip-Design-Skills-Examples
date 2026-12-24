// traffic_controller_fsm.v — Two-Road Traffic Light Controller with Emergency Override
// Verilog-2001 compatible version for yosys synthesis
//
// Three-process FSM design:
//   Process 1: Sequential state register (active-low async reset)
//   Process 2: Combinational next-state logic
//   Process 3: Combinational Moore output logic
//
// State encoding: one-hot (5 states)

`timescale 1ns/1ps

module traffic_controller_fsm (
    input  wire        clk,         // System clock
    input  wire        rst_n,       // Active-low asynchronous reset
    input  wire        phase_done,  // Current phase duration completed
    input  wire        emergency,   // Emergency vehicle detected
    output reg         ns_red,      // North-South red light
    output reg         ns_yellow,   // North-South yellow light
    output reg         ns_green,    // North-South green light
    output reg         ew_red,      // East-West red light
    output reg         ew_yellow,   // East-West yellow light
    output reg         ew_green     // East-West green light
);

    // -----------------------------------------------------------------------
    // State encoding — one-hot, 5 states
    // -----------------------------------------------------------------------
    localparam [4:0]
        NS_GREEN   = 5'b00001,
        NS_YELLOW  = 5'b00010,
        EW_GREEN   = 5'b00100,
        EW_YELLOW  = 5'b01000,
        ALL_RED    = 5'b10000;

    reg [4:0] state, next_state;

    // -----------------------------------------------------------------------
    // Process 1: State register — async active-low reset, synchronous update
    // Reset state: NS_GREEN
    // -----------------------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            state <= NS_GREEN;
        else
            state <= next_state;
    end

    // -----------------------------------------------------------------------
    // Process 2: Combinational next-state logic
    // Priority: emergency > phase_done > hold
    // -----------------------------------------------------------------------
    always @* begin
        next_state = state;

        case (state)
            NS_GREEN: begin
                if (emergency)
                    next_state = ALL_RED;
                else if (phase_done)
                    next_state = NS_YELLOW;
            end

            NS_YELLOW: begin
                if (emergency)
                    next_state = ALL_RED;
                else if (phase_done)
                    next_state = EW_GREEN;
            end

            EW_GREEN: begin
                if (emergency)
                    next_state = ALL_RED;
                else if (phase_done)
                    next_state = EW_YELLOW;
            end

            EW_YELLOW: begin
                if (emergency)
                    next_state = ALL_RED;
                else if (phase_done)
                    next_state = NS_GREEN;
            end

            ALL_RED: begin
                if (!emergency)
                    next_state = NS_GREEN;
            end

            default: begin
                next_state = ALL_RED;
            end
        endcase
    end

    // -----------------------------------------------------------------------
    // Process 3: Combinational Moore output logic
    // Default assignments prevent latches
    // -----------------------------------------------------------------------
    always @* begin
        ns_red    = 1'b0;
        ns_yellow = 1'b0;
        ns_green  = 1'b0;
        ew_red    = 1'b0;
        ew_yellow = 1'b0;
        ew_green  = 1'b0;

        case (state)
            NS_GREEN: begin
                ns_green = 1'b1;
                ew_red   = 1'b1;
            end

            NS_YELLOW: begin
                ns_yellow = 1'b1;
                ew_red    = 1'b1;
            end

            EW_GREEN: begin
                ew_green = 1'b1;
                ns_red   = 1'b1;
            end

            EW_YELLOW: begin
                ew_yellow = 1'b1;
                ns_red    = 1'b1;
            end

            ALL_RED: begin
                ns_red = 1'b1;
                ew_red = 1'b1;
            end

            default: begin
                // Defaults already applied
            end
        endcase
    end

endmodule