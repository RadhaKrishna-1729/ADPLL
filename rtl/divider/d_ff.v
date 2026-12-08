module d_ff (
    input d,
    input clk,
    output reg q = 1'b0
);
    always @(posedge clk) begin
        q <= d;
    end
endmodule