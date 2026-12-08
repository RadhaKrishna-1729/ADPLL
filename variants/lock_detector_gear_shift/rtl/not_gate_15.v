`timescale 1ps / 1fs
module not_gate_15(input in, output out);
    assign #15 out=~in;
endmodule
