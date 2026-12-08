`timescale 1ps / 1fs
module custom_dff_tdc_cell(input capture_clear, input tdc_input, output reg data_out);
   
    always @(posedge capture_clear) begin
        data_out <= tdc_input;
    end
endmodule
