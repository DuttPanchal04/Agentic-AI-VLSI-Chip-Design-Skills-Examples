module dft_candidate (
    input  wire clk,
    input  wire rst_n,
    input  wire enable,
    input  wire [3:0] data_in,
    output reg  [3:0] data_out
);

wire gated_clk;

// Problem 1: Combinational clock gating
assign gated_clk = clk & enable;

// Problem 2: Asynchronous reset
always @(posedge gated_clk or negedge rst_n) begin
    if (!rst_n)
        data_out <= 4'b0000;
    else
        data_out <= data_in;
end

// Problem 3: Incomplete combinational assignment (latch)
reg [3:0] temp;

always @(*) begin
    if (enable)
        temp = data_in;
end

endmodule
