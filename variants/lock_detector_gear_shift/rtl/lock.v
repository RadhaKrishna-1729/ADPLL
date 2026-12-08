`timescale 1ps / 1fs

module Lock_Detector #(
    parameter WIDTH = 12,
    parameter MIN_THRESHOLD = 4,
    parameter LOCK_CYCLES = 64
) (
    input capture_clear,
    input [WIDTH-1:0] phase_error,
    output reg LOCK_ACHIEVED = 1'b0
);

    reg [6:0] count = 7'd0;

    wire within_threshold = (phase_error <= MIN_THRESHOLD[WIDTH-1:0]);

    always @(posedge capture_clear) begin
        if (within_threshold) begin
            if (count == LOCK_CYCLES-1) begin
                count <= count;
                LOCK_ACHIEVED <= 1'b1;
            end else begin
                count <= count + 1'b1;
            end
        end else begin
            count <= 7'd0;
            LOCK_ACHIEVED <= 1'b0;
        end
    end

endmodule