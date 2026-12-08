`timescale 1ps / 1fs
module mux21_wide #(parameter WIDTH = 17) (   // changed default from 21
    input  wire [WIDTH-1:0] in0,
    input  wire [WIDTH-1:0] in1,
    input  wire sel,
    output wire [WIDTH-1:0] out
);
    genvar i;
    generate
        for (i = 0; i < WIDTH; i = i + 1) begin : bitmux
            mux21 m (.in0(in0[i]), .in1(in1[i]), .sel(sel), .out(out[i]));   // removed invalid #1
        end
    endgenerate
endmodule