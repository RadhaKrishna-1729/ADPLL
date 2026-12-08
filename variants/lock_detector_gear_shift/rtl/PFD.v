`timescale 1ps / 1fs
module PFD(input clk_fdbck,
           input clk_ref, 
           output up, 
           output down,
           output flag,
           output tdc_input,
           output capture_clear);
    wire reset;
    
    and #10 AND(reset,up,down);
    d_flip_flop dff0(.clk(clk_ref),.reset(reset),.D(1'b1),.Q(up));
    d_flip_flop dff1(.clk(clk_fdbck),.reset(reset),.D(1'b1),.Q(down));
    
    //mux_2_1 mux_flag(.s(up),.i0(1'b1),.i1(1'b0),.out(flag));
    
    assign tdc_input     = up | down;
    
    assign capture_clear = ~(tdc_input);
    
    reg async_flag; 
    initial begin
        async_flag = 1'b0;
    end
    always @(posedge up) begin
        if (!down) begin
            async_flag <= 1'b1;  
        end
    end

    always @(posedge down) begin
        if (!up) begin
            async_flag <= 1'b0;  
        end
    end

    reg synced_flag;
    initial begin
        synced_flag=1'b0;
        end

    always @(posedge capture_clear) begin
    synced_flag <= async_flag; 
    end
    assign flag = synced_flag;
    
    
endmodule