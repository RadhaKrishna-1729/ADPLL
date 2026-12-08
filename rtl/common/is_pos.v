`timescale 1ps / 1fs

module is_pos #(parameter width = 17)
    (
    input wire [width-1:0] a,
    output wire out_
    );
    
    mux21 mm (.in0(1'd1), .in1(1'd0), .sel(a[width-1]), .out(out_));
endmodule

module is_neg #(parameter width = 17)
    (
    input wire [width-1:0] a,
    output wire out_
    );
    
    mux21 mm (.in0(1'd0), .in1(1'd1), .sel(a[width-1]), .out(out_));
endmodule
