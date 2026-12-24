//-----------------------------------------------------------------------------
// Module: timer
// Description: 8-bit programmable timer/counter with synchronous reset,
//              enable, terminal count pulse, and selectable output.
//-----------------------------------------------------------------------------
`default_nettype none

module timer #(
    parameter int DATA_WIDTH = 8
) (
    // Clock and Reset
    input  logic                    clk,
    input  logic                    rst,

    // Control inputs
    input  logic                    i_en,
    input  logic                    i_sel,

    // Data inputs
    input  logic [DATA_WIDTH-1:0]   i_data,
    input  logic [DATA_WIDTH-1:0]   i_limit,

    // Control outputs
    output logic                    o_done,

    // Data outputs
    output logic [DATA_WIDTH-1:0]   o_q
);

    //-------------------------------------------------------------------------
    // Local Parameters
    //-------------------------------------------------------------------------
    localparam logic [DATA_WIDTH-1:0] ZERO = '0;

    //-------------------------------------------------------------------------
    // Signal Declarations
    //-------------------------------------------------------------------------
    logic [DATA_WIDTH-1:0] count;
    logic                  count_at_limit;

    //-------------------------------------------------------------------------
    // Combinational Logic
    //-------------------------------------------------------------------------
    always_comb begin
        count_at_limit = (count == i_limit);
    end

    // Output mux: Q must always have a valid combinational value
    always_comb begin
        o_q = i_data;              // Default: SEL=0 selects DATA
        if (i_sel)                 // SEL=1 selects counter
            o_q = count;
    end

    //-------------------------------------------------------------------------
    // Sequential Logic
    //-------------------------------------------------------------------------
    // Synchronous active-high reset (canonical idiom for sync-reset recognition)
    always_ff @(posedge clk) begin
        if (rst) begin
            count   <= ZERO;
            o_done  <= 1'b0;
        end else begin
            o_done  <= 1'b0;       // Default: DONE pulses for one cycle

            if (i_en) begin
                if (count_at_limit) begin
                    count  <= ZERO;
                    o_done <= 1'b1; // Pulse DONE when terminal count reached
                end else begin
                    count  <= count + 1'b1;
                end
            end
        end
    end

    //-------------------------------------------------------------------------
    // Assertions (synthesis translate_off)
    //-------------------------------------------------------------------------
    // synthesis translate_off
    // DONE should only pulse for one cycle when limit is reached
    always_ff @(posedge clk) begin
        if (rst) begin
            // No check during reset
        end else begin
            // DONE must not stay high for more than one cycle consecutively
            assert (!(o_done && $past(o_done)))
                else $error("DONE asserted for more than one consecutive cycle");

            // When EN=0, counter must hold
            if (!i_en)
                assert ($stable(count))
                    else $error("Counter changed while EN=0");

            // When EN=1 and not at limit, counter must increment
            if (i_en && !count_at_limit)
                assert (count == $past(count) + 1)
                    else $error("Counter did not increment correctly");

            // When EN=1 and at limit, counter must wrap to zero
            if (i_en && count_at_limit)
                assert (count == ZERO)
                    else $error("Counter did not wrap to zero at limit");

            // Output Q must never be X/Z
            assert (!$isunknown(o_q))
                else $error("Output Q is unknown (X/Z)");
        end
    end
    // synthesis translate_on

endmodule

`default_nettype wire