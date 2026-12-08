`timescale 1ps / 1fs

module mux21(
    input wire in0,
    input wire in1,
    input wire sel,
    output wire out
    );

    wire sel_n;
    wire w0;
    wire w1;

    not #1 u0 (sel_n, sel);
    and #1 u1 (w0, in0, sel_n);
    and #1 u2 (w1, in1, sel);
    or  #1 u3 (out, w0, w1);
endmodule