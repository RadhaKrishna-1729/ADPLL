`timescale 1ns / 1ps
module TDC(input tdc_input,input capture_clear,output [9:0]data_out);
    
    wire t0;
    wire t0_15;
    wire [1023:0]data;
    wire [1024:0] TDC_input;
    wire [1024:0] capture_clear_cell;
    not_gate n0(.in(tdc_input),.out(t0));
    not_gate n1(.in(t0),.out(TDC_input[0]));
    
    not_gate_15 n0_15(.in(capture_clear),.out(t0_15));
    not_gate_15 n1_15(.in(t0_15),.out(capture_clear_cell[0]));
    
    genvar i;
    
    generate for(i=0;i<1024;i=i+1)
        begin: TDC_cell_calling
            TDC_cell TDC_cell_instantiation (.tdc_input(TDC_input[i]),
                                             .capture_clear(capture_clear_cell[i]),
                                             .tdc_input_out(TDC_input[i+1]),
                                             .data(data[i]),
                                             .capture_clear_out(capture_clear_cell[i+1]));
        end
    endgenerate
    
    Therm_to_Digital therm_dig(.data(data),.capture_clear(capture_clear),.data_out(data_out));
    
endmodule
