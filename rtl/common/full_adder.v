`timescale 1ps / 1fs

module single_adder(
    input wire A,
    input wire B,
    input wire Cin,
    output wire S,
    output wire Cout
);
    assign S = A ^ B ^ Cin;
    assign Cout = (A & B) | (Cin & (A ^ B));
endmodule

module full_adder#(
    parameter INPUT_WIDTH = 10
)(
        input wire [INPUT_WIDTH-1:0] A,
        input wire [INPUT_WIDTH-1:0] B,
        input wire Cin,
        output wire [INPUT_WIDTH-1:0] S,
        output wire Cout,
        output wire CinMSB
    );
    
    wire [INPUT_WIDTH:0] internal_carries;
    assign internal_carries[0] = Cin;
    assign Cout = internal_carries[INPUT_WIDTH];
    assign CinMSB = internal_carries[INPUT_WIDTH-1];
    
    genvar i;
    generate
        for (i = 0; i < INPUT_WIDTH; i = i + 1) begin : internal_adder
            single_adder adder (
                .A(A[i]),
                .B(B[i]),
                .Cin(internal_carries[i]),
                .S(S[i]),
                .Cout(internal_carries[i+1])
            );
         end
     endgenerate
    
endmodule
