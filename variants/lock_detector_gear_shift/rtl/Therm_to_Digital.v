`timescale 1ps / 1fs
module Therm_to_Digital(
    input [1023:0] data,
    input capture_clear,
    output reg [9:0] data_out
);

integer i;
reg [9:0] count;
reg found_zero;

initial begin
    data_out = 10'b0;
    count = 10'b0;
end

always @(posedge capture_clear) begin
    count = 0;
    found_zero = 0;

    for(i = 0; i < 1024; i = i + 1) begin
        if(data[i] == 1'b1 && found_zero == 1'b0) begin
            count = count + 1;
        end else begin
            found_zero = 1'b1; 
        end
    end
    
    data_out <= count;
end

endmodule