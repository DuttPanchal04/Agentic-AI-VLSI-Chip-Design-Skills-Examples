// pipeline_synth.sv — Yosys-compatible version for synthesis
// (Without packed struct typedef which yosys 0.9 doesn't support)

`default_nettype none
`timescale 1ns/1ps

module pipeline_synth #(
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

    // Internal pipeline registers
    logic             valid_pipe [0:STAGES-1];
    logic [WIDTH-1:0] data_pipe  [0:STAGES-1];

    // Generate-for creates STAGES pipeline registers
    genvar i;
    generate
        for (i = 0; i < STAGES; i++) begin : gen_pipe
            if (i == 0) begin : gen_stage_0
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

    // Output assignments
    assign valid_out = valid_pipe[STAGES-1];
    assign data_out  = data_pipe[STAGES-1];

endmodule