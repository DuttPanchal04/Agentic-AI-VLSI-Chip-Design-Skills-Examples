module handshake_assertions #(
    parameter int DATA_WIDTH = 8
) (
    input  logic                  clk,
    input  logic                  rst_n,
    input  logic                  valid,
    input  logic                  ready,
    input  logic [DATA_WIDTH-1:0] data
);

    // =====================================================================
    // ASSUMPTIONS: Constrain environment inputs
    // =====================================================================

    // Reset is asserted for at least one cycle initially
    assume property (@(posedge clk) disable iff (!rst_n)
        $rose(!rst_n) |-> ##1 rst_n);

    // Ready can only change when valid is low or transaction completes
    // (Prevents ready toggling randomly during a valid transaction)
    assume property (@(posedge clk) disable iff (!rst_n)
        valid && !ready |=> $stable(ready));

    // =====================================================================
    // CONCURRENT ASSERTIONS: Protocol requirements
    // =====================================================================

    // Requirement 1: When valid=1 and ready=0, valid must remain asserted
    // in the next clock cycle (valid holds until ready)
    property p_valid_holds_until_ready;
        @(posedge clk) disable iff (!rst_n)
        valid && !ready |=> valid;
    endproperty
    assert property (p_valid_holds_until_ready)
        else $error("REQ1 FAIL: valid deasserted before ready was asserted");

    // Requirement 2: When valid=1 and ready=0, data must remain stable
    // in the next clock cycle (data holds during backpressure)
    property p_data_stable_during_backpressure;
        @(posedge clk) disable iff (!rst_n)
        valid && !ready |=> $stable(data);
    endproperty
    assert property (p_data_stable_during_backpressure)
        else $error("REQ2 FAIL: data changed while valid=1 and ready=0");

    // Requirement 3: A transaction is accepted when valid=1 and ready=1
    // (Handshake completion - no additional constraint needed, but we can
    //  assert that valid implies a future ready in reasonable time)
    property p_eventually_ready;
        @(posedge clk) disable iff (!rst_n)
        valid |-> ##[0:16] ready;
    endproperty
    assert property (p_eventually_ready)
        else $error("REQ3 FAIL: valid never met with ready within bound");

    // Requirement 4: Support consecutive transactions
    // After a transaction (valid && ready), next cycle can start new one
    property p_consecutive_transactions;
        @(posedge clk) disable iff (!rst_n)
        (valid && ready) |=> (valid |-> ##[0:16] ready);
    endproperty
    assert property (p_consecutive_transactions)
        else $error("REQ4 FAIL: cannot start new transaction after previous completes");

    // Additional: Valid should not glitch (stable during active transaction)
    property p_valid_no_glitch;
        @(posedge clk) disable iff (!rst_n)
        valid |=> valid || ready; // If valid, next cycle either still valid or ready came
    endproperty
    assert property (p_valid_no_glitch)
        else $error("EXTRA FAIL: valid glitched (deasserted without ready)");

    // Additional: Data should be unknown (X) when valid is low
    // This is a common design practice - data is don't-care when not valid
    property p_data_unknown_when_invalid;
        @(posedge clk) disable iff (!rst_n)
        !valid |-> $isunknown(data);
    endproperty
    // Note: This is a design choice, commented out as it may not apply to all designs
    // assert property (p_data_unknown_when_invalid)
    //     else $error("EXTRA FAIL: data not X when valid=0");

    // =====================================================================
    // COVER PROPERTIES: Demonstrate reachability of important scenarios
    // =====================================================================

    // Cover: Simple handshake (valid and ready in same cycle)
    cover property (@(posedge clk) disable iff (!rst_n)
        valid && ready)
        "COVER: Single-cycle handshake";

    // Cover: Backpressure - valid held while ready=0, then ready=1
    cover property (@(posedge clk) disable iff (!rst_n)
        valid && !ready ##[1:4] ready)
        "COVER: Backpressure resolved";

    // Cover: Consecutive transactions
    cover property (@(posedge clk) disable iff (!rst_n)
        (valid && ready) ##1 (valid && ready))
        "COVER: Consecutive transactions";

    // Cover: Multiple cycles of backpressure
    cover property (@(posedge clk) disable iff (!rst_n)
        valid && !ready ##[2:5] ready)
        "COVER: Extended backpressure";

    // Cover: Reset recovery
    cover property (@(posedge clk)
        !rst_n ##1 rst_n ##[1:5] (valid && ready))
        "COVER: Reset recovery to transaction";

endmodule


// =====================================================================
// BIND MODULE TEMPLATE (for integrating with DUT)
// =====================================================================
/*
module handshake_dut #(
    parameter int DATA_WIDTH = 8
) (
    input  logic                  clk,
    input  logic                  rst_n,
    input  logic                  valid,
    output logic                  ready,
    input  logic [DATA_WIDTH-1:0] data
);
    // DUT implementation here
endmodule

// Bind assertions to DUT
bind handshake_dut handshake_assertions #(
    .DATA_WIDTH (DATA_WIDTH)
) assertions_inst (
    .clk   (clk),
    .rst_n (rst_n),
    .valid (valid),
    .ready (ready),
    .data  (data)
);
*/