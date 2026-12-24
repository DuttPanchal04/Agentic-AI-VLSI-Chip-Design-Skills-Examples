// tb_pipeline.sv — Self-checking testbench for pipeline.sv
//
// Tests:
//   1. Known value with valid propagates through STAGES cycles
//   2. Reset clears all pipeline stages mid-flight
//   3. valid_in=0 produces valid_out=0 after STAGES cycles
//   4. Interleaved valid/invalid transactions

`default_nettype none
`timescale 1ns/1ps

module tb_pipeline;

    // Parameters under test
    localparam int STAGES = 4;
    localparam int WIDTH  = 8;

    // DUT ports
    logic            clk;
    logic            rst_n;
    logic            valid_in;
    logic [WIDTH-1:0] data_in;
    logic            valid_out;
    logic [WIDTH-1:0] data_out;

    // Instantiate DUT
    pipeline #(
        .STAGES(STAGES),
        .WIDTH (WIDTH)
    ) dut (
        .clk      (clk),
        .rst_n    (rst_n),
        .valid_in (valid_in),
        .data_in  (data_in),
        .valid_out(valid_out),
        .data_out (data_out)
    );

    // Clock generation: 10 ns period
    initial clk = 1'b0;
    always #5 clk = ~clk;

    // Test stimulus
    logic test_failed;

    initial begin
        test_failed = 1'b0;
        rst_n       = 1'b0;
        valid_in    = 1'b0;
        data_in     = 8'h00;

        // Assert reset for 3 cycles
        repeat (3) @(posedge clk);
        #1;
        rst_n = 1'b1;

        // ----------------------------------------------------------------
        // Test 1: Inject known value with valid and verify it appears STAGES cycles later
        // ----------------------------------------------------------------

        // Wait one cycle after reset release
        @(posedge clk); #1;

        // Drive known value for one cycle with valid asserted
        valid_in = 1'b1;
        data_in  = 8'hA5;
        @(posedge clk); #1;

        // Drive zeros with valid deasserted so we can track the A5 bubble
        valid_in = 1'b0;
        data_in  = 8'h00;

        // Wait STAGES-1 more cycles; A5 should reach output after STAGES total
        repeat (STAGES - 1) @(posedge clk); #1;

        // data_out should hold 8'hA5 and valid_out should be 1
        if (data_out !== 8'hA5 || valid_out !== 1'b1) begin
            $display("FAIL: Test1 propagation: expected valid=1 data=0xA5 got valid=%0b data=0x%02X after %0d stages", valid_out, data_out, STAGES);
            test_failed = 1'b1;
            $finish;
        end

        // Next cycle: valid_out should be 0 (since valid_in was 0)
        @(posedge clk); #1;
        if (valid_out !== 1'b0) begin
            $display("FAIL: Test1 valid deassert: expected valid=0 got valid=%0b", valid_out);
            test_failed = 1'b1;
            $finish;
        end

        // ----------------------------------------------------------------
        // Test 2: Reset clears pipeline mid-flight
        // ----------------------------------------------------------------

        // Fill pipeline with non-zero values
        valid_in = 1'b1;
        data_in  = 8'hFF;
        repeat (STAGES) @(posedge clk); #1;

        // Assert reset while pipeline is full
        rst_n = 1'b0;
        @(posedge clk); #1;

        // Output should be cleared to 0 after reset asserts
        if (data_out !== 8'h00 || valid_out !== 1'b0) begin
            $display("FAIL: Test2 reset: expected valid=0 data=0x00 got valid=%0b data=0x%02X after reset", valid_out, data_out);
            test_failed = 1'b1;
            $finish;
        end

        // Release reset; verify pipeline stays cleared with no input
        rst_n   = 1'b1;
        valid_in = 1'b0;
        data_in  = 8'h00;
        @(posedge clk); #1;

        if (data_out !== 8'h00 || valid_out !== 1'b0) begin
            $display("FAIL: Test2 post-reset: expected valid=0 data=0x00 got valid=%0b data=0x%02X", valid_out, data_out);
            test_failed = 1'b1;
            $finish;
        end

        // ----------------------------------------------------------------
        // Test 3: Interleaved valid/invalid transactions
        // ----------------------------------------------------------------

        // Drive pattern: valid=1/data=0x11, valid=0, valid=1/data=0x22, valid=0
        // First valid at this cycle (call it T)
        valid_in = 1'b1; data_in = 8'h11; @(posedge clk); #1;
        // T+1: bubble
        valid_in = 1'b0; data_in = 8'h00; @(posedge clk); #1;
        // T+2: second valid
        valid_in = 1'b1; data_in = 8'h22; @(posedge clk); #1;
        // T+3: bubble (no clock wait after this)
        valid_in = 1'b0; data_in = 8'h00;

        // First transaction appears at T+STAGES = T+4
        // We are currently at T+3 (after #1 from T+2), so wait 1 more cycle
        repeat (STAGES - 3) @(posedge clk); #1;

        // First valid data should appear (at T+4)
        if (data_out !== 8'h11 || valid_out !== 1'b1) begin
            $display("FAIL: Test3 first transaction: expected valid=1 data=0x11 got valid=%0b data=0x%02X", valid_out, data_out);
            test_failed = 1'b1;
            $finish;
        end

        // Next cycle: invalid (bubble)
        @(posedge clk); #1;
        if (valid_out !== 1'b0) begin
            $display("FAIL: Test3 bubble: expected valid=0 got valid=%0b", valid_out);
            test_failed = 1'b1;
            $finish;
        end

        // Next cycle: second valid data
        @(posedge clk); #1;
        if (data_out !== 8'h22 || valid_out !== 1'b1) begin
            $display("FAIL: Test3 second transaction: expected valid=1 data=0x22 got valid=%0b data=0x%02X", valid_out, data_out);
            test_failed = 1'b1;
            $finish;
        end

        // ----------------------------------------------------------------
        // All checks passed
        // ----------------------------------------------------------------
        $display("PASS: All tests passed!");
        $finish;
    end

    // Safety timeout
    initial begin
        #10000;
        $display("FAIL: simulation timeout");
        $finish;
    end

    // VCD dump for waveform viewing
    initial begin
        $dumpfile("pipeline.vcd");
        $dumpvars(0, tb_pipeline);
    end

endmodule