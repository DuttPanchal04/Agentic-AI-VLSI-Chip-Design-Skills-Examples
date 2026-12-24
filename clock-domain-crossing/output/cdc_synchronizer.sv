`timescale 1ns/1ps
`default_nettype none

// ============================================================================
// cdc_synchronizer.sv — Asynchronous Interrupt and Event Synchronizer
// ============================================================================
// Transfers a level-sensitive interrupt (irq_src) and a single-cycle event
// pulse (event_pulse_src) from a 100 MHz source clock domain to an independent
// 40 MHz destination clock domain.
// ============================================================================

// ---------------------------------------------------------------------------
// 2-FF Synchronizer (single-bit, parameterized stages)
// Compatible with older Yosys (Verilog-2005 frontend)
// ---------------------------------------------------------------------------
module sync_2ff #(
    parameter WIDTH  = 1,  // Signal width (only safe for Gray/one-hot if >1)
    parameter STAGES = 2   // Synchronizer depth (use 3 for f_dst > 500 MHz)
) (
    input  wire             clk_dst,
    input  wire             rst_n,
    input  wire [WIDTH-1:0] d,
    output reg  [WIDTH-1:0] q
);

    // Vivado: place FFs adjacent, prevent logic insertion
    // Yosys: preserve the register chain
    (* ASYNC_REG = "TRUE", preserve = "true" *)
    reg [WIDTH-1:0] pipe [STAGES-1:0];

    integer i;
    always @(posedge clk_dst or negedge rst_n) begin
        if (!rst_n) begin
            for (i = 0; i < STAGES; i = i + 1)
                pipe[i] <= {WIDTH{1'b0}};
        end else begin
            pipe[0] <= d;
            for (i = 1; i < STAGES; i = i + 1)
                pipe[i] <= pipe[i-1];
        end
    end

    always @* q = pipe[STAGES-1];

endmodule


// ---------------------------------------------------------------------------
// Reset Synchronizer (async assert, sync deassert)
// ---------------------------------------------------------------------------
module reset_sync (
    input  wire clk_dst,
    input  wire async_rst_n,
    output wire sync_rst_n
);

    (* ASYNC_REG = "TRUE", preserve = "true" *)
    reg [1:0] rst_pipe;

    always @(posedge clk_dst or negedge async_rst_n) begin
        if (!async_rst_n)
            rst_pipe <= 2'b00;
        else
            rst_pipe <= {rst_pipe[0], 1'b1};
    end

    assign sync_rst_n = rst_pipe[1];

endmodule


// ---------------------------------------------------------------------------
// Pulse Synchronizer (toggle-based)
// ---------------------------------------------------------------------------
// Transfers a single-cycle pulse from clk_src domain to clk_dst domain.
// Guarantees no pulses are lost (provided source pulse width >= 1 src cycle)
// and no spurious pulses are generated.
// Source must not re-pulse until previous toggle is visible in destination
// (minimum separation: (STAGES + 1) destination clock cycles).
// ---------------------------------------------------------------------------
module pulse_sync #(
    parameter STAGES = 2
) (
    input  wire clk_src,
    input  wire clk_dst,
    input  wire rst_src_n,
    input  wire rst_dst_n,
    input  wire pulse_in,   // 1-cycle pulse in clk_src domain
    output wire pulse_out   // 1-cycle pulse in clk_dst domain
);

    reg toggle_src;
    reg toggle_dst_q, toggle_dst_d;

    // Toggle register in source domain — toggles on each input pulse
    always @(posedge clk_src or negedge rst_src_n) begin
        if (!rst_src_n)
            toggle_src <= 1'b0;
        else if (pulse_in)
            toggle_src <= ~toggle_src;
    end

    // Synchronize toggle to destination domain
    wire toggle_dst_sync;
    sync_2ff #(.WIDTH(1), .STAGES(STAGES)) u_sync (
        .clk_dst(clk_dst),
        .rst_n  (rst_dst_n),
        .d      (toggle_src),
        .q      (toggle_dst_sync)
    );

    // Edge detect in destination domain -> generates 1-cycle pulse
    always @(posedge clk_dst or negedge rst_dst_n) begin
        if (!rst_dst_n)
            toggle_dst_d <= 1'b0;
        else
            toggle_dst_d <= toggle_dst_sync;
    end

    assign toggle_dst_q = toggle_dst_sync;
    assign pulse_out = toggle_dst_q ^ toggle_dst_d;

endmodule


// ---------------------------------------------------------------------------
// Top-level CDC Synchronizer
// ---------------------------------------------------------------------------
module cdc_synchronizer #(
    parameter SYNC_STAGES = 2  // Stages for 2-FF synchronizers (2 or 3)
) (
    input  wire clk_src,           // Source clock (100 MHz)
    input  wire clk_dst,           // Destination clock (40 MHz)
    input  wire arst_n,            // Common async active-low reset
    input  wire irq_src,           // Level-sensitive interrupt (clk_src domain)
    input  wire event_pulse_src,   // Single-cycle event pulse (clk_src domain)
    output wire irq_dst,           // Synchronized interrupt level (clk_dst domain)
    output wire event_pulse_dst    // Single-cycle event pulse (clk_dst domain)
);

    // -----------------------------------------------------------------------
    // Independent reset synchronization per clock domain
    // -----------------------------------------------------------------------
    wire rst_src_n;
    wire rst_dst_n;

    reset_sync u_reset_src (
        .clk_dst   (clk_src),
        .async_rst_n (arst_n),
        .sync_rst_n  (rst_src_n)
    );

    reset_sync u_reset_dst (
        .clk_dst   (clk_dst),
        .async_rst_n (arst_n),
        .sync_rst_n  (rst_dst_n)
    );

    // -----------------------------------------------------------------------
    // Interrupt Synchronization (level-sensitive, single-bit)
    // Uses 2-FF synchronizer with ASYNC_REG attribute
    // -----------------------------------------------------------------------
    wire irq_sync_q;

    sync_2ff #(
        .WIDTH (1),
        .STAGES(SYNC_STAGES)
    ) u_irq_sync (
        .clk_dst(clk_dst),
        .rst_n  (rst_dst_n),
        .d      (irq_src),
        .q      (irq_sync_q)
    );

    assign irq_dst = irq_sync_q;

    // -----------------------------------------------------------------------
    // Event Pulse Synchronization (toggle-based pulse synchronizer)
    // Guarantees exactly one destination-cycle pulse per accepted source event
    // -----------------------------------------------------------------------
    pulse_sync #(
        .STAGES(SYNC_STAGES)
    ) u_pulse_sync (
        .clk_src      (clk_src),
        .clk_dst      (clk_dst),
        .rst_src_n    (rst_src_n),
        .rst_dst_n    (rst_dst_n),
        .pulse_in     (event_pulse_src),
        .pulse_out    (event_pulse_dst)
    );

endmodule

`default_nettype wire