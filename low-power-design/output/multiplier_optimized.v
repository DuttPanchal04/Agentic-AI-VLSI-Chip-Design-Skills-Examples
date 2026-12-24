module multiplier_optimized (
    input  wire       clk,
    input  wire       enable,
    input  wire [7:0] a,
    input  wire [7:0] b,
    output reg  [15:0] result
);

wire [7:0] isolated_a;
wire [7:0] isolated_b;
wire [15:0] product;

assign isolated_a = enable ? a : 8'b0;
assign isolated_b = enable ? b : 8'b0;

assign product = isolated_a * isolated_b;

always @(posedge clk) begin
    if (enable)
        result <= product;
end

endmodule