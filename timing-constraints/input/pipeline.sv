
module data_pipeline (
    input  logic       clk,
    input  logic       rst_n,
    input  logic       valid_in,
    input  logic [7:0] data_in,

    output logic       valid_out,
    output logic [7:0] data_out
);

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        valid_out <= 1'b0;
        data_out  <= 8'b0;
    end
    else begin
        valid_out <= valid_in;
        if (valid_in)
            data_out <= data_in;
    end
end

endmodule
