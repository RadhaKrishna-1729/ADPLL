`timescale 1ps / 1fs

module ring_osc (
    input  wire [15:0] dwc,
    output wire        f_dco
);

    localparam N          = 511;
    localparam CENTER_DWC = 16'd32768; // 2^16 / 2
    localparam CENTER_IDX = 11'd19;    // 2GHz 
    localparam SHIFT      = 8;         // resolution  

    (* dont_touch = "true" *) wire [N-1:0] RO;

    // --- Index Calculation ---
    wire signed [16:0] delta          = $signed({1'b0, dwc}) - $signed({1'b0, CENTER_DWC});
    wire signed [16:0] delta_shifted  = delta >>> SHIFT;
    wire signed [11:0] index_signed   = $signed({1'b0, CENTER_IDX}) - (delta_shifted <<< 1);

    wire is_pos_w;
    is_pos #(.width(12)) p (
        .a   (index_signed),
        .out_(is_pos_w)
    );

    wire [10:0] index_min_bound;
    mux21_wide #(.WIDTH(11)) m0 (
        .in0 (11'd1),
        .in1 (index_signed[10:0]),
        .sel (is_pos_w),
        .out (index_min_bound)
    );

    wire signed [11:0] diff_hi = $signed({1'b0, N-2}) - $signed({1'b0, index_min_bound});
    wire is_max_w;
    is_neg #(.width(12)) p2 (
        .a   (diff_hi),
        .out_(is_max_w)
    );

    (* dont_touch = "true" *) wire [10:0] index;
    mux21_wide #(.WIDTH(11)) m1 (
        .in0 (index_min_bound),
        .in1 (N-2),
        .sel (is_max_w),
        .out (index)
    );

    // --- SAFE INDEX LATCHING ---
    // Only update index_safe when feedback_tap goes LOW.
    // This prevents switching taps in the middle of a HIGH pulse!
    reg [10:0] index_safe;
    initial index_safe = CENTER_IDX;

    // Direct dynamic lookup using the retimed index
    wire feedback_tap = RO[index_safe];

    always @(negedge feedback_tap) begin
        index_safe <= index;
    end

    // --- Ring Oscillator Chain ---
    (* dont_touch = "true" *)
    buf #125 buff (RO[0], feedback_tap);

    genvar k;
    generate
        for (k = 1; k < N; k = k + 1) begin : chain
            (* dont_touch = "true" *)
            not #125 inv (RO[k], RO[k-1]);
        end
    endgenerate

    assign f_dco = RO[0];

    // --- Clean Startup Initialization ---
    // Force only RO[0] to zero at start to launch EXACTLY ONE wave edge
    initial begin
        force RO[0] = 1'b0;
        #1000;
        release RO[0];
    end

endmodule




// 2-to-1 Glitchless Clock Multiplexer (Break-Before-Make)
module glitchless_mux21 (
    input  wire clk0,    // Input clock/tap 0
    input  wire clk1,    // Input clock/tap 1
    input  wire sel,     // 0: select clk0, 1: select clk1
    output wire clk_out
);
    reg q0, q1;

    // Latch selection on the FALLING edge of each respective input clock.
    // This guarantees the clock is LOW when the path connects or disconnects,
    // eliminating any high-level pulse clipping or runt pulses.
    always @(negedge clk0) begin
        q0 <= ~sel & ~q1;
    end

    always @(negedge clk1) begin
        q1 <= sel & ~q0;
    end

    assign clk_out = (clk0 & q0) | (clk1 & q1);
endmodule