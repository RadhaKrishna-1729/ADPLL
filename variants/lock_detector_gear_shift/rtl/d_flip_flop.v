`timescale 1ps / 1fs
module d_flip_flop(input clk, D, reset, output reg Q);
    
    initial begin
        Q=0;
    end
    
    always @(posedge clk or posedge reset)
    begin
        if(reset)
        Q<=1'b0;
        else
        Q<=D;
    end
endmodule
