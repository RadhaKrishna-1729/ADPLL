`timescale 1ps / 1fs

module top_module(
    input wire clk_ref, 
    input wire [10:0] fracN_in, // FIX: Make this an input so it's not a constant 0
    output wire clk_adpll
);
    
    (* keep = "true" *) wire [15:0] out;
    (* keep = "true" *) wire clk_fdbck;
    
    // Protect the Phase/Frequency Detector
    (* dont_touch = "true" *) 
    Par_1_and_PIC my_part1_and_part2(
        .clk_fdbck(clk_fdbck),
        .clk_ref(clk_ref), 
        .out(out)
    );
    
    // Protect the Ring Oscillator
    (* dont_touch = "true" *) 
    ring_osc ring_osc_inst(
        .dwc(out),
        .f_dco(clk_adpll)
    );
    
    wire [4:0] N = 5'b10100;
    (* keep = "true" *) wire signed [3:0] fracOUT;
    (* keep = "true" *) wire [5:0] finalN = $signed({1'b0, N}) + $signed(fracOUT);
    
    // Protect the Frequency Divider
    (* dont_touch = "true" *) 
    freqDivIntN #(.WIDTH(6)) freq_div (
        .N_un(finalN), 
        .FASTCLK(clk_adpll), 
        .divCLK(clk_fdbck)
    );
    
    // Protect the Fractional Accumulator
    (* dont_touch = "true" *) 
    fracaccgated #(.WIDTH(11)) fracacc (
        .fracN(fracN_in), // Use the input port here!
        .CLK(clk_fdbck), 
        .Y(fracOUT)
    );

endmodule