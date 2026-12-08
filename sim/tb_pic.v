`timescale 1ps/1fs

// module tb_PIC();
//     reg signed [11:0] inp;
//     wire signed [11:0] out;
//     // multiplier #(.INPUT_WIDTH(16), .K_len(4), .K_float(2)) uut (
//     //     .K(4'b1010), // 2.5
//     //     .error(inp),
//     //     .OUT(out)
//     // );

//     multiplier #(.INPUT_WIDTH(12), .K_len(4), .K_float(2)) uut (
//         .K(4'b1000), // 3.25
//         .error(inp),
//         .OUT(out)
//     );

//     initial begin
//         inp = 12'b0;
//         #500 inp = 12'sd2000;
//         #500 inp = -12'sd20;
//         #500 inp = -12'sd250;
//         #500 inp = 12'sd30;
//         #500 $finish;
//     end

// endmodule

// module tb_PIC();
//     reg [12:0] err;
//     wire [15:0] out;
//     reg refclk;
//     PIC #(.INPUT_WIDTH(13), .OUTPUT_WIDTH(16)) uut (
//         .error_flagged(err),
//         .OUT(out),
//         .REFCLK(refclk)
//     );

//     initial begin
//         refclk = 1'b0;
//         err = 13'b0;

//         #250 err <= 13'b0111110000110;
//     end

//     always begin
//         #100 refclk <= ~refclk;
//     end

// endmodule

// module tb_PIC();
//     reg ref;
//     wire out;
//     freqDivIntN #(.WIDTH(4)) fre (
//         .N_un(4'b1000),
//         .FASTCLK(ref),
//         .divCLK(out)
//     );
//     initial begin
//         ref = 1'b0;
//     end

//     always begin
//         #100 ref = ~ref;
//     end
// endmodule