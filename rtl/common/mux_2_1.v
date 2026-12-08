`timescale 1ps / 1fs
module mux_2_1(input s,input i0, input i1, output out);
    assign out= s? i0:i1;
endmodule
