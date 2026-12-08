`timescale 1ps / 1fs
module TDC_cell(input tdc_input, capture_clear, output tdc_input_out,output wire data);
    wire t0,t1;
    
    custom_dff_tdc_cell tdc_cell(.capture_clear(capture_clear),.tdc_input(tdc_input),.data_out(data));
    
    not_gate n0(.in(tdc_input),.out(t0));
    not_gate n1(.in(t0),.out(t1));
    assign tdc_input_out = t1;
    //and(tdc_input_out,t1,data);
endmodule