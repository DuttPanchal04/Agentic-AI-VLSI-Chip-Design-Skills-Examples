module dft_friendly_example #(
    parameter int DATA_WIDTH = 4
) (
    input  wire                    clk,         // Functional clock
    input  wire                    rst_n,       // Async active-low reset (functional)
    input  wire                    enable,      // Functional enable
    input  wire                    test_mode,   // Global DFT test mode (scan_enable alias)
    input  wire [DATA_WIDTH-1:0]   data_in,     // Functional data input
    output reg  [DATA_WIDTH-1:0]   data_out     // Functional data output
);

    // ------------------------------------------------------------------------
    // Clock gating with test-mode bypass intent
    // ------------------------------------------------------------------------
    // RTL intent: clock gate controlled by 'enable'
    // DFT tool (Synopsys DFT Compiler / Cadence Modus / Siemens Tessent) will
    // replace this with a library ICG cell (e.g., CKLNQD) that has a TE pin.
    // The TE pin is connected to 'test_mode' so the gate is transparent during scan.
    // ------------------------------------------------------------------------
    wire gated_clk;
    assign gated_clk = clk & enable;  // Synthesis/DFT replaces with ICG + TE

    // ------------------------------------------------------------------------
    // Async reset with test-mode bypass
    // ------------------------------------------------------------------------
    // During scan shift (test_mode = 1), the async reset must be deasserted
    // to prevent corrupting the scan chain. The mux below expresses this intent;
    // the DFT tool inserts a physical mux on the reset net driven by test_mode.
    // ------------------------------------------------------------------------
    wire rst_n_test;
    assign rst_n_test = rst_n | test_mode;  // Deassert reset in test mode

    // ------------------------------------------------------------------------
    // Main data path flop — scannable
    // ------------------------------------------------------------------------
    // Tool replaces this flop with a scan flop (mux on D: SE ? SI : data_in).
    // The async reset uses the test-mode-qualified rst_n_test.
    // ------------------------------------------------------------------------
    always @(posedge gated_clk or negedge rst_n_test) begin
        if (!rst_n_test)
            data_out <= {DATA_WIDTH{1'b0}};
        else
            data_out <= data_in;
    end

    // ------------------------------------------------------------------------
    // Combinational logic — complete assignment (no latch)
    // ------------------------------------------------------------------------
    // If combinational 'temp' is needed, ALL branches must assign it.
    // Alternatively, make it a synchronous flop (shown below as temp_reg).
    // ------------------------------------------------------------------------
    reg [DATA_WIDTH-1:0] temp_comb;

    always @(*) begin
        if (enable)
            temp_comb = data_in;
        else
            temp_comb = {DATA_WIDTH{1'b0}};  // Explicit else — no latch inferred
    end

    // ------------------------------------------------------------------------
    // Optional: synchronous version (scannable flop instead of combinational)
    // ------------------------------------------------------------------------
    // Use this if 'temp' needs to hold state. This flop will also be scanned.
    // ------------------------------------------------------------------------
    reg [DATA_WIDTH-1:0] temp_reg;

    always @(posedge clk or negedge rst_n_test) begin
        if (!rst_n_test)
            temp_reg <= {DATA_WIDTH{1'b0}};
        else if (enable)
            temp_reg <= data_in;
    end

endmodule


// ============================================================================
// Module: dft_friendly_example_with_scan_ports
// ============================================================================
// This variant shows explicit scan chain ports for illustration.
// In practice, the DFT tool adds these during 'insert_dft' — you do NOT
// manually write scan chains at RTL. This is for educational reference only.
// ============================================================================
module dft_friendly_example_with_scan_ports #(
    parameter int DATA_WIDTH = 4
) (
    // Functional pins
    input  wire                    clk,
    input  wire                    rst_n,
    input  wire                    enable,
    input  wire [DATA_WIDTH-1:0]   data_in,
    output wire [DATA_WIDTH-1:0]   data_out,

    // DFT pins (added by tool during insertion; shown here for reference)
    input  wire                    test_mode,      // Global test mode
    input  wire                    scan_enable,    // Shift(1) / Capture(0)
    input  wire                    scan_in,        // Scan chain input
    output wire                    scan_out        // Scan chain output
);

    // Internal signals
    wire gated_clk;
    wire rst_n_test;
    wire scan_clk;      // Scan clock (may be same as clk or separate pin)

    // Clock gating intent (tool inserts ICG with TE = test_mode)
    assign gated_clk = clk & enable;

    // Reset bypass in test mode
    assign rst_n_test = rst_n | test_mode;

    // Scan clock mux (functional vs test) — tool inserts
    assign scan_clk = test_mode ? clk : 1'b0;  // Simplified; real flow uses clock controller

    // ------------------------------------------------------------------------
    // Scan flop conceptual structure (tool-generated)
    // ------------------------------------------------------------------------
    // This is what the tool creates from the RTL flop above.
    // DO NOT write this manually — shown for understanding only.
    // ------------------------------------------------------------------------
    /*
    always @(posedge scan_clk or negedge rst_n_test) begin
        if (!rst_n_test)
            data_out <= '0;
        else if (scan_enable)
            data_out <= {data_out[DATA_WIDTH-2:0], scan_in};  // Shift
        else
            data_out <= data_in;                                // Capture
    end

    assign scan_out = data_out[0];  // LSB of chain (example)
    */

    // Actual RTL — tool transforms this into the scan flop above
    reg [DATA_WIDTH-1:0] data_out_reg;

    always @(posedge gated_clk or negedge rst_n_test) begin
        if (!rst_n_test)
            data_out_reg <= '0;
        else
            data_out_reg <= data_in;
    end

    assign data_out = data_out_reg;

endmodule


// ============================================================================
// Example: Top-level test mode wiring (conceptual)
// ============================================================================
// This shows how test_mode / scan_enable propagate from chip pins.
// ============================================================================
module dft_top_example (
    input  wire        clk,
    input  wire        por_n,          // Power-on reset
    input  wire        test_mode_pin,  // Dedicated or muxed pin
    input  wire        scan_en_pin,    // Dedicated or muxed pin
    input  wire        scan_in,        // Chain input
    output wire        scan_out,       // Chain output
    // ... functional pins ...
    output wire        test_mode,      // Global test mode to all blocks
    output wire        scan_enable     // Scan enable to all blocks
);

    // Test mode qualification (typical)
    assign test_mode = test_mode_pin;
    assign scan_enable = test_mode_pin & scan_en_pin;  // Scan only active in test mode

    // Reset generation
    wire rst_n;
    assign rst_n = por_n;  // In test mode, POR may be bypassed; DFT tool handles

    // Instantiate DFT-ready blocks
    // dft_friendly_example u_block (.test_mode(test_mode), ...);

endmodule