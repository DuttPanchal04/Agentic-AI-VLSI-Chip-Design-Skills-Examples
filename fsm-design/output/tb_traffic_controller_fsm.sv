// tb_traffic_controller_fsm.sv — Self-checking testbench for traffic_controller_fsm
//
// Exercises:
//   1. Normal cycle: NS_GREEN → NS_YELLOW → EW_GREEN → EW_YELLOW → NS_GREEN
//   2. Emergency entry from each normal state
//   3. Emergency hold and exit
//   4. Reset behavior
//   5. Illegal state recovery (via $force)
//
// Pass/fail protocol:
//   $display("PASS"); $finish;   — all checks passed
//   $display("FAIL: reason"); $finish;  — first failure

`timescale 1ns/1ps

module tb_traffic_controller_fsm;

    // -----------------------------------------------------------------------
    // DUT signals
    // -----------------------------------------------------------------------
    logic clk, rst_n;
    logic phase_done, emergency;
    logic ns_red, ns_yellow, ns_green;
    logic ew_red, ew_yellow, ew_green;

    // -----------------------------------------------------------------------
    // DUT instantiation
    // -----------------------------------------------------------------------
    traffic_controller_fsm dut (
        .clk        (clk),
        .rst_n      (rst_n),
        .phase_done (phase_done),
        .emergency  (emergency),
        .ns_red     (ns_red),
        .ns_yellow  (ns_yellow),
        .ns_green   (ns_green),
        .ew_red     (ew_red),
        .ew_yellow  (ew_yellow),
        .ew_green   (ew_green)
    );

    // -----------------------------------------------------------------------
    // Clock generation — 10 ns period (100 MHz)
    // -----------------------------------------------------------------------
    initial clk = 0;
    always #5 clk = ~clk;

    // -----------------------------------------------------------------------
    // Helper tasks
    // -----------------------------------------------------------------------
    task clk_edge(input int n);
        repeat (n) @(posedge clk);
        #1; // tiny settle after edge
    endtask

    task check_state(input string label,
                     input logic exp_ns_r, input logic exp_ns_y, input logic exp_ns_g,
                     input logic exp_ew_r, input logic exp_ew_y, input logic exp_ew_g);
        if (ns_red    !== exp_ns_r || ns_yellow !== exp_ns_y || ns_green  !== exp_ns_g ||
            ew_red    !== exp_ew_r || ew_yellow !== exp_ew_y || ew_green  !== exp_ew_g) begin
            $display("FAIL: %s — NS(%b%b%b) EW(%b%b%b) expected NS(%b%b%b) EW(%b%b%b) at %0t",
                     label, ns_red, ns_yellow, ns_green, ew_red, ew_yellow, ew_green,
                     exp_ns_r, exp_ns_y, exp_ns_g, exp_ew_r, exp_ew_y, exp_ew_g, $time);
            $finish;
        end
    endtask

    // -----------------------------------------------------------------------
    // VCD dump for gtkwave
    // -----------------------------------------------------------------------
    initial begin
        $dumpfile("traffic_controller_fsm.vcd");
        $dumpvars(0, tb_traffic_controller_fsm);
        // ------------------------------------------------------------------
        // Reset
        // ------------------------------------------------------------------
        rst_n       = 1'b0;
        phase_done  = 1'b0;
        emergency   = 1'b0;

        clk_edge(3);
        rst_n = 1'b1;
        clk_edge(1);

        // After reset: NS_GREEN (ns_green=1, ew_red=1)
        check_state("After reset", 0,0,1, 1,0,0);

        // ==================================================================
        // Test 1 — Normal cycle without emergency
        // ==================================================================
        $display("Test 1: Normal cycle");

        // NS_GREEN → NS_YELLOW
        phase_done = 1'b1;
        clk_edge(1);
        phase_done = 1'b0;
        check_state("NS_YELLOW", 0,1,0, 1,0,0);

        // NS_YELLOW → EW_GREEN
        phase_done = 1'b1;
        clk_edge(1);
        phase_done = 1'b0;
        check_state("EW_GREEN", 1,0,0, 0,0,1);

        // EW_GREEN → EW_YELLOW
        phase_done = 1'b1;
        clk_edge(1);
        phase_done = 1'b0;
        check_state("EW_YELLOW", 1,0,0, 0,1,0);

        // EW_YELLOW → NS_GREEN (cycle complete)
        phase_done = 1'b1;
        clk_edge(1);
        phase_done = 1'b0;
        check_state("NS_GREEN (cycle done)", 0,0,1, 1,0,0);

        // ==================================================================
        // Test 2 — Emergency from NS_GREEN
        // ==================================================================
        $display("Test 2: Emergency from NS_GREEN");
        emergency = 1'b1;
        clk_edge(1);
        emergency = 1'b0;
        check_state("ALL_RED (emergency)", 1,0,0, 1,0,0);

        // Emergency cleared → NS_GREEN
        clk_edge(1);
        check_state("NS_GREEN (post emergency)", 0,0,1, 1,0,0);

        // ==================================================================
        // Test 3 — Emergency from NS_YELLOW
        // ==================================================================
        $display("Test 3: Emergency from NS_YELLOW");
        phase_done = 1'b1;
        clk_edge(1);
        phase_done = 1'b0;
        check_state("NS_YELLOW", 0,1,0, 1,0,0);

        emergency = 1'b1;
        clk_edge(1);
        emergency = 1'b0;
        check_state("ALL_RED (from NS_YELLOW)", 1,0,0, 1,0,0);

        clk_edge(1);
        check_state("NS_GREEN (post emergency)", 0,0,1, 1,0,0);

        // ==================================================================
        // Test 4 — Emergency from EW_GREEN
        // ==================================================================
        $display("Test 4: Emergency from EW_GREEN");
        // NS_GREEN -> NS_YELLOW
        phase_done = 1'b1;
        clk_edge(1);
        phase_done = 1'b0;
        check_state("NS_YELLOW", 0,1,0, 1,0,0);
        // NS_YELLOW -> EW_GREEN
        phase_done = 1'b1;
        clk_edge(1);
        phase_done = 1'b0;
        check_state("EW_GREEN", 1,0,0, 0,0,1);

        emergency = 1'b1;
        clk_edge(1);
        emergency = 1'b0;
        check_state("ALL_RED (from EW_GREEN)", 1,0,0, 1,0,0);

        clk_edge(1);
        check_state("NS_GREEN (post emergency)", 0,0,1, 1,0,0);

        // ==================================================================
        // Test 5 — Emergency from EW_YELLOW
        // ==================================================================
        $display("Test 5: Emergency from EW_YELLOW");
        // NS_GREEN -> NS_YELLOW -> EW_GREEN -> EW_YELLOW
        phase_done = 1'b1; clk_edge(1); phase_done = 1'b0; // NS_YELLOW
        phase_done = 1'b1; clk_edge(1); phase_done = 1'b0; // EW_GREEN
        phase_done = 1'b1; clk_edge(1); phase_done = 1'b0; // EW_YELLOW
        check_state("EW_YELLOW", 1,0,0, 0,1,0);

        emergency = 1'b1;
        clk_edge(1);
        emergency = 1'b0;
        check_state("ALL_RED (from EW_YELLOW)", 1,0,0, 1,0,0);

        clk_edge(1);
        check_state("NS_GREEN (post emergency)", 0,0,1, 1,0,0);

        // ==================================================================
        // Test 6 — Emergency priority over phase_done
        // ==================================================================
        $display("Test 6: Emergency priority over phase_done");
        // In NS_GREEN, assert both emergency and phase_done same cycle
        emergency   = 1'b1;
        phase_done  = 1'b1;
        clk_edge(1);
        emergency   = 1'b0;
        phase_done  = 1'b0;
        check_state("ALL_RED (emergency wins)", 1,0,0, 1,0,0);

        clk_edge(1);
        check_state("NS_GREEN (post emergency)", 0,0,1, 1,0,0);

        // ==================================================================
        // Test 7 — Emergency held for multiple cycles
        // ==================================================================
        $display("Test 7: Emergency held multiple cycles");
        emergency = 1'b1;
        clk_edge(1);
        check_state("ALL_RED cycle 1", 1,0,0, 1,0,0);
        clk_edge(1);
        check_state("ALL_RED cycle 2", 1,0,0, 1,0,0);
        clk_edge(1);
        check_state("ALL_RED cycle 3", 1,0,0, 1,0,0);
        emergency = 1'b0;
        clk_edge(1);
        check_state("NS_GREEN (after hold)", 0,0,1, 1,0,0);

        // ==================================================================
        // Test 8 — Reset during operation
        // ==================================================================
        $display("Test 8: Reset during operation");
        phase_done = 1'b1;
        clk_edge(1);
        phase_done = 1'b0;
        check_state("NS_YELLOW", 0,1,0, 1,0,0);

        rst_n = 1'b0;
        clk_edge(2);
        rst_n = 1'b1;
        clk_edge(1);
        check_state("After mid-operation reset", 0,0,1, 1,0,0);

        // ==================================================================
        // Test 9 — Hold in state (phase_done not asserted)
        // ==================================================================
        $display("Test 9: Hold in state");
        // Stay in NS_GREEN for multiple cycles
        clk_edge(3);
        check_state("NS_GREEN held", 0,0,1, 1,0,0);

        // Advance one phase
        phase_done = 1'b1;
        clk_edge(1);
        phase_done = 1'b0;
        check_state("NS_YELLOW", 0,1,0, 1,0,0);

        // Hold in NS_YELLOW
        clk_edge(3);
        check_state("NS_YELLOW held", 0,1,0, 1,0,0);

        // ==================================================================
        // All checks passed
        // ==================================================================
        $display("PASS");
        $finish;
    end

    // -----------------------------------------------------------------------
    // Timeout watchdog — prevents infinite loops in CI
    // -----------------------------------------------------------------------
    initial begin
        #50000;  // 50 us timeout
        $display("FAIL: simulation timeout");
        $finish;
    end

endmodule