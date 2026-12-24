
module ALU(
    input clk,
    input rst,
    input en,
    input [7:0] a,
    input [7:0] b,
    input [1:0] sel,
    output reg [15:0] result
);

always @(posedge clk) begin
    if (rst) begin
        result = 0;
    end
    else if (en) begin
        case (sel)
            2'b00: result = a + b;
            2'b01: result = a * b;
            2'b10: result = a / b;
            2'b11: result = a % b;
        endcase
    end
end

endmodule
