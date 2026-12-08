`timescale 1ps / 1fs
module TDC_cell(input tdc_input, capture_clear, output tdc_input_out,output wire data, output wire capture_clear_out);
    wire t0,t1;
    wire t0_15,t1_15;
    
    custom_dff_tdc_cell tdc_cell(.capture_clear(capture_clear),.tdc_input(tdc_input),.data_out(data));
    
    not_gate n0(.in(tdc_input),.out(t0));
    not_gate n1(.in(t0),.out(t1));
    
    not_gate_15 n0_15(.in(capture_clear),.out(t0_15));
    not_gate_15 n1_15(.in(t0_15),.out(t1_15));
    
    assign tdc_input_out = t1;
    assign capture_clear_out = t1_15;
    //and(tdc_input_out,t1,data);
endmodule