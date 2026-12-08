`timescale 1ps / 1fs

module ring_osc(
    input [15:0] dwc,
    output wire f_dco
    );
    
    localparam N = 511;
    localparam CENTER_DWC = 16'd32768; // 2^16 / 2
    localparam CENTER_IDX = 11'd249;  // 2GHz 
    localparam SHIFT = 8; // resolution  

    (*dont_touch = "true"*) wire [N-1:0] RO;

    wire signed [16:0] delta = $signed({1'b0, dwc}) - $signed({1'b0, CENTER_DWC});
    wire signed [16:0] delta_shifted = delta >>> SHIFT;
    wire signed [11:0] index_signed = $signed({1'b0, CENTER_IDX}) - (delta_shifted <<< 1);

    wire is_pos_w;
    is_pos #(.width(12)) p (.a(index_signed), .out_(is_pos_w));

    wire [10:0] index_min_bound;
    mux21_wide #(.WIDTH(11)) m0 (
        .in0 (11'd1),
        .in1 (index_signed[10:0]),
        .sel (is_pos_w),
        .out (index_min_bound)
    );

    wire signed [11:0] diff_hi = $signed({1'b0, N-2}) - $signed({1'b0, index_min_bound});
    wire is_max_w;
    is_neg #(.width(12)) p2 (.a(diff_hi), .out_(is_max_w));

    wire [10:0] index;
    mux21_wide #(.WIDTH(11)) m1 (
        .in0 (index_min_bound),
        .in1 (N-2),
        .sel (is_max_w),
        .out (index)
    );

    wire feedback_tap = RO[index];

    (* dont_touch = "true" *)
    buf #1 buff (RO[0], feedback_tap);

    genvar k;
    generate
        for (k = 1; k < N; k = k + 1) begin : chain
            (* dont_touch = "true" *)
            not #1 inv (RO[k], RO[k-1]);
        end
    endgenerate

    assign f_dco = RO[0];

endmodule