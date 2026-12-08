`timescale 1ps / 1fs

module negreg #(
    parameter WIDTH = 5
) (
    input wire [WIDTH-1:0] INP,
    input wire CLK,
    output reg [WIDTH-1:0] OUT
);

    initial begin
      OUT = {WIDTH{1'b0}};
    end

    always @(negedge CLK) begin
        OUT <= INP;
    end
endmodule

module freqDivIntN #(
    parameter WIDTH = 5
) (
        input wire [WIDTH-1:0] N_un,
        input wire FASTCLK,
        output wire divCLK
);
    wire [WIDTH-1:0] feedback_internal;
    wire [WIDTH-1:0] sum;

    // wire [WIDTH-1:0] N = N_un;
    reg [WIDTH-1:0] N;
    initial begin
        N = {6'd20};
    end
    always @(posedge FASTCLK) begin
        if (reached_N) N <= N_un;
    end

    full_adder #(.INPUT_WIDTH(WIDTH)) fa (
        .A('b1),
        .B(feedback_internal),
        .Cin(1'b0),
        .S(sum)
    );

    wire [WIDTH-1:0] xored = N ^ sum;
    wire or_gated = |xored;
    wire [WIDTH-1:0] regINP = sum & {WIDTH{or_gated}};

    register #(.WIDTH(WIDTH)) acc (
        .INP(regINP),
        .OUT(feedback_internal),
        .CLK(FASTCLK)
    );

    wire [WIDTH-1:0] half_N = {1'b0, N[WIDTH-1:1]};
    wire reached_N = ~or_gated;

    wire [WIDTH-1:0] xor_half = sum ^ half_N;
    wire reached_halfN = ~|xor_half;

    wire pos_pulse;
    wire neg_pulse;

    wire keep_state = pos_pulse & ~reached_halfN;
    wire next_pos_state = reached_N | keep_state;

    register #(.WIDTH(1)) pos_reg (
        .INP(next_pos_state),
        .OUT(pos_pulse),
        .CLK(FASTCLK)
    );

    negreg #(.WIDTH(1)) neg_reg (
        .INP(pos_pulse),
        .OUT(neg_pulse),
        .CLK(FASTCLK)
    );

    assign divCLK = pos_pulse | (N[0] & neg_pulse);


endmodule
