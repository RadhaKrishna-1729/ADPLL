`timescale 1ps / 1fs

module ring_osc (
    input  wire        enable, // NEW: Required for real hardware startup
    input  wire [15:0] dwc,
    output wire        f_dco
);

    localparam N          = 511;
    localparam CENTER_DWC = 16'd32768; // 2^16 / 2
    localparam CENTER_IDX = 11'd19;    // 2GHz 
    localparam SHIFT      = 8;         // resolution  

    // TELL THE SYNTHESIZER THIS LOOP IS INTENTIONAL
    (* ALLOW_COMBINATORIAL_LOOPS = "true", keep = "true", dont_touch = "true" *) 
    wire [N-1:0] RO;

    // --- Index Calculation (Unchanged) ---
    wire signed [16:0] delta          = $signed({1'b0, dwc}) - $signed({1'b0, CENTER_DWC});
    wire signed [16:0] delta_shifted  = delta >>> SHIFT;
    wire signed [11:0] index_signed   = $signed({1'b0, CENTER_IDX}) - (delta_shifted <<< 1);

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

    (* dont_touch = "true" *) wire [10:0] index;
    mux21_wide #(.WIDTH(11)) m1 (
        .in0 (index_min_bound),
        .in1 (N-2),
        .sel (is_max_w),
        .out (index)
    );

    // --- SAFE INDEX LATCHING ---
    reg [10:0] index_safe;
    initial index_safe = CENTER_IDX;

    (* keep = "true" *) wire feedback_tap;
    assign feedback_tap = RO[index_safe];

    always @(negedge feedback_tap) begin
        index_safe <= index;
    end

    // --- SYTHESIZABLE RING OSCILLATOR CHAIN ---
    
    // Replace RO[0] buffer with a NAND gate for hardware startup
    // When enable=0, feedback_tap is blocked, RO[0] goes HIGH, chain settles.
    // When enable=1, it acts as an inverter, starting the oscillation wave.
    (* dont_touch = "true" *)
    assign RO[0] = ~(feedback_tap & enable); 

    genvar k;
    generate
        for (k = 1; k < N; k = k + 1) begin : chain
            // Instantiate the custom protected module instead of 'not'
            hard_inverter inv_inst (
                .in(RO[k-1]),
                .out(RO[k])
            );
        end
    endgenerate

    assign f_dco = RO[0];

endmodule