module multiplier (
    input  wire       clk,
    input  wire       enable,
    input  wire [7:0] a,
    input  wire [7:0] b,
    output reg  [15:0] result
);

wire [15:0] product;

assign product = a * b;

always @(posedge clk) begin
    if (enable)
        result <= product;
end

endmodule
