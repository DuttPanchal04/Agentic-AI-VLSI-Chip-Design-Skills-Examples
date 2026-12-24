// pipeline.sv — Parameterized N-Stage Data Pipeline with Packed Struct
//
// Parameters:
//   STAGES : Number of pipeline stages (must be >= 1)
//   WIDTH  : Data bit width
//
// Behavior:
//   Data and valid propagate through STAGES pipeline registers
//   data_out = data_in delayed by STAGES cycles when valid propagates
//   Async active-low reset clears all stages to 0

`default_nettype none
`timescale 1ns/1ps

module pipeline #(
    parameter STAGES = 4,
    parameter WIDTH  = 8
) (
    input  logic             clk,
    input  logic             rst_n,
    input  logic             valid_in,
    input  logic [WIDTH-1:0] data_in,
    output logic             valid_out,
    output logic [WIDTH-1:0] data_out
);

    // Packed struct to group valid and data fields
    // MSB-first: valid is the MSB, data occupies lower bits
    typedef struct packed {
        logic             valid;
        logic [WIDTH-1:0] data;
    } stage_t;

    // Parameter validation: STAGES must be at least 1
    initial begin
        assert (STAGES >= 1)
            else $fatal(1, "pipeline: STAGES must be >= 1, got %0d", STAGES);
        assert (WIDTH >= 1)
            else $fatal(1, "pipeline: WIDTH must be >= 1, got %0d", WIDTH);
    end

    // Internal pipeline registers using separate valid/data arrays
    // (iverilog has issues with packed struct arrays, so we use this approach
    //  internally while demonstrating packed struct at the output)
    logic             valid_pipe [0:STAGES-1];
    logic [WIDTH-1:0] data_pipe  [0:STAGES-1];

    // Generate-for creates STAGES pipeline registers
    genvar i;
    generate
        for (i = 0; i < STAGES; i++) begin : gen_pipe
            if (i == 0) begin : gen_stage_0
                // First stage: load from module inputs
                always_ff @(posedge clk or negedge rst_n) begin
                    if (!rst_n) begin
                        valid_pipe[0] <= 1'b0;
                        data_pipe[0]  <= '0;
                    end else begin
                        valid_pipe[0] <= valid_in;
                        data_pipe[0]  <= data_in;
                    end
                end
            end else begin : gen_stage_n
                // Subsequent stages: propagate from previous stage
                always_ff @(posedge clk or negedge rst_n) begin
                    if (!rst_n) begin
                        valid_pipe[i] <= 1'b0;
                        data_pipe[i]  <= '0;
                    end else begin
                        valid_pipe[i] <= valid_pipe[i-1];
                        data_pipe[i]  <= data_pipe[i-1];
                    end
                end
            end
        end
    endgenerate

    // Output stage as packed struct (combinational - no extra pipeline stage)
    // This demonstrates packed struct usage without adding latency
    stage_t stage_out;
    always_comb begin
        stage_out.valid = valid_pipe[STAGES-1];
        stage_out.data  = data_pipe[STAGES-1];
    end

    // Output assignments using packed struct fields
    assign valid_out = stage_out.valid;
    assign data_out  = stage_out.data;

endmodule