(* keep_hierarchy = "yes", dont_touch = "true" *)
module hard_inverter (
    input wire in,
    output wire out
);
    // For Xilinx, uncomment the LUT primitive below for guaranteed results:
    LUT1 #(.INIT(2'b01)) inv_lut (.O(out), .I0(in));
    
    // Generic RTL approach (works on most ASICs/FPGAs if hierarchy is kept)
    //assign out = ~in;
    
    // Keep simulation delay for your testbenches
    // assign #125 out = ~in; 
endmodule