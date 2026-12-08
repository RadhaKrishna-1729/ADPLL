`timescale 1ns / 1ps
module Part_1(input clk_fdbck,clk_ref,output [9:0]data_out,
           output up, 
           output down,
           output flag,
           output lock);
           
    wire capture_clear;
    wire tdc_input;
    PFD pfd(.clk_fdbck(clk_fdbck),
            .clk_ref(clk_ref),.up(up),
            .down(down),.flag(flag),
            .tdc_input(tdc_input),.capture_clear(capture_clear));
    TDC tdc(.tdc_input(tdc_input),.data_out(data_out),.capture_clear(capture_clear));
    
    wire LOCK_ACHIEVED;
    Lock_Detector #(.WIDTH(10), .MIN_THRESHOLD(500), .LOCK_CYCLES(64)) lock_detector (.capture_clear(capture_clear), .phase_error(data_out), .LOCK_ACHIEVED(LOCK_ACHIEVED));
    assign lock = LOCK_ACHIEVED;
endmodule
