module counter_buggy (
    input  wire       clk,
    input  wire       rst,
    input  wire       enable,
    output reg  [3:0] count
);

always @(posedge clk) begin
    if (rst)
        count <= 4'd0;
    else if (enable)
        count <= count + 1'b1;
end

endmodule


module tb;

reg clk = 0;
reg rst = 0;
reg enable = 0;
wire [3:0] count;

counter_buggy dut (
    .clk(clk),
    .rst(rst),
    .enable(enable),
    .count(count)
);

always #5 clk = ~clk;

initial begin
    $dumpfile("waves.vcd");
    $dumpvars(1, dut);

    rst = 1;
    #10;
    rst = 0;

    enable = 1;
    #50;

    enable = 0;
    #20;

    $finish;
end

endmodule
