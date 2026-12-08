`timescale 1ps / 1fs
module not_gate(input in, output out);
    assign #150 out=~in;
endmodule
