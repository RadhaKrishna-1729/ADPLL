`timescale 1ps / 1fs
module top_module(input clk_ref, output clk_adpll);
    
    wire [15:0]out;
    wire clk_fdbck;
    Par_1_and_PIC my_part1_and_part2(.clk_fdbck(clk_fdbck),.clk_ref(clk_ref), .out(out));
    wire [15:0] dcw;
    wire delayed_adpll;
    assign #10 delayed_adpll = clk_adpll;
    customreg assdf (.INP(out), .OUT(dcw), .CLK(delayed_adpll));
    ring_osc ring_osc(.dwc(dcw),.f_dco(clk_adpll));
    // wire [15:0] delayed_out;
    // assign #10 delayed_out = out;
    // ring_osc ring_osc(.dwc(delayed_out),.f_dco(clk_adpll));
    // freq_div freq_div_10x(.f_in(clk_adpll),.f_out(clk_fdbck));
    wire [4:0] N = 5'b10100;
    wire signed [3:0] fracOUT;
    // 20.25
    wire [5:0] finalN = $signed({1'b0, N}) + $signed(fracOUT);
    freqDivIntN #(.WIDTH(6)) freq_div (.N_un(finalN), .FASTCLK(clk_adpll), .divCLK(clk_fdbck));
    fracaccgated #(.WIDTH(11)) fracacc (.fracN(11'd509), .CLK(clk_fdbck), .Y(fracOUT));
endmodule

module customreg(input wire [15:0] INP, input wire CLK, output reg [15:0] OUT);
    initial begin
        OUT = 16'd32768;
    end

    always @(posedge CLK) begin
        OUT <= INP;
    end

endmodule