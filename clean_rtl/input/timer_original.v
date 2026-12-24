module TimerThing(
    output reg DONE,
    input [7:0] DATA,
    input RESET,
    output reg [7:0] Q,
    input CLK,
    input EN,
    input SEL,
    input [7:0] LIMIT
);

reg [7:0] count;
reg [7:0] temp;
wire flag;

always @(posedge CLK or posedge RESET)
begin
    if (RESET)
    begin
        count = 0;
        DONE = 0;
        temp = 0;
    end
    else
    begin
        if (EN == 1)
        begin
            if (count == LIMIT)
            begin
                count = 0;
                DONE = 1;
            end
            else
            begin
                count = count + 1;
                DONE = 0;
            end
        end
        else
        begin
            DONE = 0;
        end
    end
end

always @(*)
begin
    if (SEL == 1)
    begin
        Q <= count;
    end
    else
    begin
        if (DATA != 0)
        begin
            Q <= DATA;
        end
    end
end

always @(posedge CLK)
begin
    if (RESET == 1)
        temp = 0;
    else
        if (EN)
            temp = temp + 1;
end

assign flag = (count == 8'd255);

endmodule
