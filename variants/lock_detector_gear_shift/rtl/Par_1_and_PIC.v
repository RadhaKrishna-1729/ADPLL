`timescale 1ps / 1fs
module Par_1_and_PIC(input clk_fdbck,clk_ref, output [15:0]out);
    wire [9:0]data_out;
    wire flag;
    wire LOCK_ACHIEVED;
    Part_1 my_part_1(.clk_fdbck(clk_fdbck),.clk_ref(clk_ref),.data_out(data_out),.flag(flag), .lock(LOCK_ACHIEVED));
    
    wire [10:0]error;
    assign error={flag,data_out};

    PIC #(.INPUT_WIDTH(11), .OUTPUT_WIDTH(16)) my_PIC(.REFCLK(clk_ref), .error_flagged(error), .OUT(out), .LOCK_ACHIEVED(LOCK_ACHIEVED));
    
endmodule