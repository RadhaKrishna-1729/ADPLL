`timescale 1ps / 1fs

module fracaccgatedt #(
    parameter WIDTH = 2
) (
    input wire [WIDTH-1:0] fracN,
    input wire CLK,
    output wire signed [3:0] Y
);

    accumulator #(.WIDTH(WIDTH)) acc (
        .inp(fracN),
        .CLK(CLK),
        .err(Y[0])
    );
    assign Y[1] = 1'b0;
    assign Y[2] = 1'b0;
    assign Y[3] = 1'b0;
endmodule

module fracaccgated #(
    parameter WIDTH = 2
) (
    input wire [WIDTH-1:0] fracN,
    input wire CLK,
    output wire signed [3:0] Y
);
    wire [WIDTH-1:0] acc1;
    wire [WIDTH-1:0] acc2;
    wire [WIDTH-1:0] acc3;

    wire y1;
    wire y2;
    wire y3;

    wire dy2;
    wire dy3, ddy3;

    accumulator #(.WIDTH(WIDTH)) acc_1 (
        .inp(fracN),
        .CLK(CLK),
        .val(acc1),
        .err(y1)
    );

    accumulator #(.WIDTH(WIDTH)) acc_2 (
        .inp(acc1),
        .CLK(CLK),
        .val(acc2),
        .err(y2)
    );

    accumulator #(.WIDTH(WIDTH)) acc_3 (
        .inp(acc2),
        .CLK(CLK),
        .val(acc3),
        .err(y3)
    );

    register r21 (.INP(y2), .OUT(dy2), .CLK(CLK));
    register r31 (.INP(y3), .OUT(dy3), .CLK(CLK));
    register r32 (.INP(dy3), .OUT(ddy3), .CLK(CLK));

    wire [1:0] tempout;
    // full_adder #(.INPUT_WIDTH(1)) fa1 (
    //     .A(ddy1),
    //     .B(dy2),
    //     .Cin(y3),
    //     .S(tempout[0]),
    //     .Cout(tempout[1])
    // );

    full_adder #(.INPUT_WIDTH(1)) fa1 (
        .A(y1),
        .B(y2),
        .Cin(y3),
        .S(tempout[0]),
        .Cout(tempout[1])
    );

    // wire [3:0] neg_total = {dy3 | ddy2, dy3 | ddy2, dy3 ^ ddy2, ddy2}; // this is under 2's complement
    wire [3:0] neg_total = {dy3 | dy2, dy3 | dy2, dy3 ^ dy2, dy2};
    full_adder #(.INPUT_WIDTH(4)) fa2 (
        .A({2'b0, tempout}),
        .B(neg_total),
        .Cin(ddy3),
        .S(Y)
    );
endmodule

module accumulator #(
    parameter WIDTH = 2
) (
    input wire [WIDTH-1:0] inp,
    input wire CLK,
    output wire [WIDTH-1:0] val,
    output wire err
);
    wire [WIDTH-1:0] feedback;
    full_adder #(.INPUT_WIDTH(WIDTH)) fa (
        .A(feedback),
        .B(inp),
        .Cin(1'b0),
        .S(val),
        .Cout(err)
    );

    register #(.WIDTH(WIDTH)) rg (
        .INP(val),
        .OUT(feedback),
        .CLK(CLK)
    );
endmodule