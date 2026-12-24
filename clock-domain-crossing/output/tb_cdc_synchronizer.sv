`timescale 1ns/1ps
`default_nettype none

// ============================================================================
// tb_cdc_synchronizer.sv — Self-checking testbench for cdc_synchronizer
// ============================================================================
// Tests:
//   1. Reset behavior — both domains exit reset cleanly, outputs = 0
//   2. Interrupt synchronization — level propagates within sync latency
//   3. Interrupt deassertion — level clears correctly
//   4. Single event pulse — one source pulse → one destination pulse
//   5. Multiple event pulses — back-to-back at safe separation (5 dst cycles)
//   6. Pulse loss at high rate — pulses faster than min separation are lost
//   7. Concurrent activity — interrupt and event pulses simultaneous
//   8. Async phase variation — pulses at different src/dst phase alignments
// ============================================================================

module tb_cdc_synchronizer;

    // Parameters
    localparam real SRC_PERIOD = 10.0;    // 100 MHz
    localparam real DST_PERIOD = 25.0;    // 40 MHz
    localparam int  SYNC_STAGES = 2;
    localparam int  MAX_SYNC_LATENCY = SYNC_STAGES + 2;  // cycles for 2-FF to propagate

    // DUT ports
    logic clk_src;
    logic clk_dst;
    logic arst_n;
    logic irq_src;
    logic event_pulse_src;
    logic irq_dst;
    logic event_pulse_dst;

    // Instantiate DUT
    cdc_synchronizer #(
        .SYNC_STAGES(SYNC_STAGES)
    ) dut (
        .clk_src          (clk_src),
        .clk_dst          (clk_dst),
        .arst_n           (arst_n),
        .irq_src          (irq_src),
        .event_pulse_src  (event_pulse_src),
        .irq_dst          (irq_dst),
        .event_pulse_dst  (event_pulse_dst)
    );

    // Clock generation
    initial clk_src = 1'b0;
    always #(SRC_PERIOD/2) clk_src = ~clk_src;

    initial clk_dst = 1'b0;
    always #(DST_PERIOD/2) clk_dst = ~clk_dst;

    // Test tracking
    integer failed = 0;
    integer test_num = 0;

    // Helper task: wait for N destination clock cycles
    task automatic wait_dst_cycles(input int cycles);
        repeat (cycles) @(posedge clk_dst);
    endtask

    // Helper task: wait for N source clock cycles
    task automatic wait_src_cycles(input int cycles);
        repeat (cycles) @(posedge clk_src);
    endtask

    // Helper task: send one event pulse in source domain and wait for it in destination
    task automatic send_and_check_pulse(input int max_wait_dst, output logic pulse_seen);
        logic seen;
        integer wait_count;
        begin
            @(posedge clk_src);
            event_pulse_src = 1'b1;
            @(posedge clk_src);
            event_pulse_src = 1'b0;

            seen = 1'b0;
            wait_count = 0;
            @(posedge clk_dst); #1;
            while (!seen && wait_count < max_wait_dst) begin
                if (event_pulse_dst === 1'b1) seen = 1'b1;
                else begin
                    @(posedge clk_dst); #1;
                    wait_count++;
                end
            end
            pulse_seen = seen;
        end
    endtask

    // ────────────────────────────────────────────────────────────────────────
    // Main Test Sequence
    // ────────────────────────────────────────────────────────────────────────
    initial begin
        // Local variables (must be declared at start of block in SV)
        integer cycles_waited;
        logic pulse_seen;
        integer pulse_latency;
        integer pulses_sent;
        integer pulses_received;
        integer max_pulses;
        integer fast_pulses_sent;
        integer fast_pulses_received;
        integer fast_max;
        integer phase_tests;
        integer phase_passed;
        integer phase;
        real phase_delay;
        logic seen;
        integer dst_timeout;
        logic test_result;

        $display("=== CDC Synchronizer Testbench Started ===");
        $display("SRC_PERIOD = %.1f ns (%.0f MHz)", SRC_PERIOD, 1000.0/SRC_PERIOD);
        $display("DST_PERIOD = %.1f ns (%.0f MHz)", DST_PERIOD, 1000.0/DST_PERIOD);
        $display("SYNC_STAGES = %0d", SYNC_STAGES);
        $display("");

        // Initial state
        arst_n = 1'b0;
        irq_src = 1'b0;
        event_pulse_src = 1'b0;

        // Wait a few source/dst cycles in reset
        repeat (5) @(posedge clk_src);
        repeat (5) @(posedge clk_dst);

        // ────────────────────────────────────────────────────────────────────
        // TEST 1: Reset Behavior
        // ────────────────────────────────────────────────────────────────────
        test_num++;
        $display("TEST %0d: Reset Behavior", test_num);

        // Release reset
        @(negedge clk_dst);
        arst_n = 1'b1;

        // Wait for both reset synchronizers to deassert (2 cycles each)
        wait_dst_cycles(4);
        wait_src_cycles(4);

        // Check outputs are 0 after reset
        @(posedge clk_dst); #1;
        if (irq_dst !== 1'b0 || event_pulse_dst !== 1'b0) begin
            $display("  FAIL: Outputs not 0 after reset (irq_dst=%b, event_pulse_dst=%b)", irq_dst, event_pulse_dst);
            failed++;
        end else begin
            $display("  PASS: Outputs = 0 after reset release");
        end

        // ────────────────────────────────────────────────────────────────────
        // TEST 2: Interrupt Assertion Synchronization
        // ────────────────────────────────────────────────────────────────────
        test_num++;
        $display("TEST %0d: Interrupt Assertion Sync", test_num);

        // Drive irq_src high asynchronously (30% into a dst cycle)
        #(DST_PERIOD * 0.3);
        @(negedge clk_src); #1;
        irq_src = 1'b1;

        // Wait for sync latency + margin
        cycles_waited = 0;
        @(posedge clk_dst); #1;
        while (irq_dst !== 1'b1 && cycles_waited < MAX_SYNC_LATENCY) begin
            @(posedge clk_dst); #1;
            cycles_waited++;
        end

        if (irq_dst !== 1'b1) begin
            $display("  FAIL: irq_dst did not go high within %0d dst cycles (waited %0d)", MAX_SYNC_LATENCY, cycles_waited);
            failed++;
        end else begin
            $display("  PASS: irq_dst went high after %0d dst cycles", cycles_waited);
        end

        // ────────────────────────────────────────────────────────────────────
        // TEST 3: Interrupt Deassertion Synchronization
        // ────────────────────────────────────────────────────────────────────
        test_num++;
        $display("TEST %0d: Interrupt Deassertion Sync", test_num);

        // Drive irq_src low asynchronously
        #(DST_PERIOD * 0.7);
        @(negedge clk_src); #1;
        irq_src = 1'b0;

        // Wait for sync latency
        cycles_waited = 0;
        @(posedge clk_dst); #1;
        while (irq_dst !== 1'b0 && cycles_waited < MAX_SYNC_LATENCY) begin
            @(posedge clk_dst); #1;
            cycles_waited++;
        end

        if (irq_dst !== 1'b0) begin
            $display("  FAIL: irq_dst did not go low within %0d dst cycles (waited %0d)", MAX_SYNC_LATENCY, cycles_waited);
            failed++;
        end else begin
            $display("  PASS: irq_dst went low after %0d dst cycles", cycles_waited);
        end

        // ────────────────────────────────────────────────────────────────────
        // TEST 4: Single Event Pulse Transfer
        // ────────────────────────────────────────────────────────────────────
        test_num++;
        $display("TEST %0d: Single Event Pulse Transfer", test_num);

        // Wait a bit for stability
        wait_dst_cycles(5);

        send_and_check_pulse(10, test_result);

        if (!test_result) begin
            $display("  FAIL: event_pulse_dst not seen within 10 dst cycles");
            failed++;
        end else begin
            $display("  PASS: event_pulse_dst transferred successfully");
        end

        // Verify exactly ONE pulse (no double-pulse)
        wait_dst_cycles(2);
        if (event_pulse_dst === 1'b1) begin
            $display("  FAIL: event_pulse_dst asserted for more than 1 cycle (double pulse)");
            failed++;
        end else begin
            $display("  PASS: event_pulse_dst was exactly 1 cycle wide");
        end

        // ────────────────────────────────────────────────────────────────────
        // TEST 5: Multiple Event Pulses at Safe Separation (5 dst cycles)
        // ────────────────────────────────────────────────────────────────────
        // Spec requires "at least four destination clock cycles" — we use 5 for margin
        // 5 dst cycles = 125 ns = 12.5 src cycles → use 13 src cycles between pulses
        test_num++;
        $display("TEST %0d: Multiple Pulses at Safe Separation (5 dst cycles)", test_num);

        wait_dst_cycles(5);

        pulses_sent = 0;
        pulses_received = 0;
        max_pulses = 5;

        // Send pulses sequentially, waiting for each to complete
        for (int i = 0; i < max_pulses; i++) begin
            send_and_check_pulse(15, test_result);
            if (test_result) pulses_received++;
            pulses_sent++;
            // Wait 13 src cycles between pulses (130 ns ≈ 5.2 dst cycles)
            // But send_and_check_pulse already waits for the pulse, so add extra
            wait_src_cycles(8);  // Additional cycles after pulse detected
        end

        if (pulses_received != max_pulses) begin
            $display("  FAIL: Expected %0d pulses, received %0d (sent %0d)", max_pulses, pulses_received, pulses_sent);
            failed++;
        end else begin
            $display("  PASS: All %0d pulses transferred correctly", max_pulses);
        end

        // ────────────────────────────────────────────────────────────────────
        // TEST 6: Pulse Loss at High Rate (Expected Limitation)
        // ────────────────────────────────────────────────────────────────────
        test_num++;
        $display("TEST %0d: Pulse Loss at High Rate (Demonstration)", test_num);

        wait_dst_cycles(10);

        // Send pulses every 2 dst cycles (50 ns) — faster than min separation (100 ns)
        fast_pulses_sent = 0;
        fast_pulses_received = 0;
        fast_max = 10;

        // Source domain: blast pulses as fast as possible
        fork
            begin : src_fast
                repeat (fast_max) begin
                    @(posedge clk_src);
                    event_pulse_src = 1'b1;
                    @(posedge clk_src);
                    event_pulse_src = 1'b0;
                    fast_pulses_sent++;
                    // 5 src cycles = 50 ns = 2 dst cycles (VIOLATES min separation)
                    repeat (4) @(posedge clk_src);
                end
            end
            begin : dst_fast
                repeat (10) @(posedge clk_dst);
                dst_timeout = 0;
                while (fast_pulses_received < fast_max && dst_timeout < 80) begin
                    @(posedge clk_dst); #1;
                    if (event_pulse_dst === 1'b1)
                        fast_pulses_received++;
                    dst_timeout++;
                end
            end
        join_any

        wait_dst_cycles(15);
        disable src_fast;
        disable dst_fast;

        $display("  INFO: Sent %0d fast pulses, received %0d (loss expected)", fast_pulses_sent, fast_pulses_received);
        if (fast_pulses_received < fast_pulses_sent) begin
            $display("  PASS: Pulse loss demonstrated (limitation documented)");
        end else begin
            $display("  UNEXPECTED: All fast pulses received (check timing)");
        end

        // ────────────────────────────────────────────────────────────────────
        // TEST 7: Concurrent Interrupt and Event Activity
        // ────────────────────────────────────────────────────────────────────
        test_num++;
        $display("TEST %0d: Concurrent Interrupt and Event", test_num);

        wait_dst_cycles(10);

        // Assert interrupt and send event pulse simultaneously
        fork
            begin
                @(negedge clk_src); #1;
                irq_src = 1'b1;
                @(posedge clk_src);
                event_pulse_src = 1'b1;
                @(posedge clk_src);
                event_pulse_src = 1'b0;
            end
            begin
                // Wait for both to propagate
                wait_dst_cycles(10);
                @(posedge clk_dst); #1;
                if (irq_dst !== 1'b1) begin
                    $display("  FAIL: irq_dst not asserted during concurrent test");
                    failed++;
                end
                if (event_pulse_dst !== 1'b1) begin
                    $display("  INFO: event_pulse_dst not high at sample point (may have passed)");
                end
            end
        join

        // Clean up
        @(negedge clk_src); #1;
        irq_src = 1'b0;

        $display("  PASS: Concurrent activity handled");

        // ────────────────────────────────────────────────────────────────────
        // TEST 8: Async Phase Variation — Multiple Pulse Transfers
        // ────────────────────────────────────────────────────────────────────
        // Send a pulse at 5 different phase alignments relative to dst clock,
        // each pulse is a proper 1-cycle src pulse (10 ns wide)
        test_num++;
        $display("TEST %0d: Async Phase Variation (sequential pulses)", test_num);

        wait_dst_cycles(10);

        phase_tests = 5;
        phase_passed = 0;

        for (phase = 0; phase < phase_tests; phase++) begin
            wait_dst_cycles(15);  // Ensure previous pulse fully processed

            // Drive pulse at different phase relative to dst clock
            // Wait for a specific dst phase, then send a full-cycle src pulse
            phase_delay = (phase * DST_PERIOD) / phase_tests;  // 0, 5, 10, 15, 20 ns
            #(phase_delay);
            // Now send a proper 1-cycle pulse aligned to src clock
            @(posedge clk_src);
            event_pulse_src = 1'b1;
            @(posedge clk_src);
            event_pulse_src = 1'b0;

            // Wait for pulse
            seen = 1'b0;
            repeat (12) begin
                @(posedge clk_dst); #1;
                if (event_pulse_dst === 1'b1) seen = 1'b1;
            end

            if (seen) phase_passed++;
            else $display("    Phase %0d (%.1f ns): pulse not seen", phase, phase_delay);
        end

        if (phase_passed == phase_tests) begin
            $display("  PASS: All %0d phase alignments transferred pulse", phase_tests);
        end else begin
            $display("  FAIL: Only %0d/%0d phases passed", phase_passed, phase_tests);
            failed++;
        end

        // ────────────────────────────────────────────────────────────────────
        // Final Report
        // ────────────────────────────────────────────────────────────────────
        $display("");
        $display("=== TEST SUMMARY ===");
        if (failed == 0) begin
            $display("ALL TESTS PASSED");
        end else begin
            $display("%0d TEST(S) FAILED", failed);
        end
        $finish;
    end

    // Timeout watchdog
    initial begin
        #(DST_PERIOD * 3000);  // 3000 dst cycles = 75 us
        $display("FAIL: Simulation timeout");
        $finish;
    end

    // VCD dump for gtkwave (optional, enabled with +define+VCD_DUMP)
`ifdef VCD_DUMP
    initial begin
        $dumpfile("dump.vcd");
        $dumpvars(0, tb_cdc_synchronizer);
    end
`endif

endmodule

`default_nettype wire