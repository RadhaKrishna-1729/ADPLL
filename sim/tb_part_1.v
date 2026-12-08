`timescale 1ps / 1fs

module Part_1_tb;

    reg clk_ref;
    reg clk_fdbck;

    wire [11:0] data_out;
    wire up;
    wire down;
    wire flag;

    // DUT
    Part_1 dut (
        .clk_fdbck(clk_fdbck),
        .clk_ref(clk_ref),
        .data_out(data_out),
        .up(up),
        .down(down),
        .flag(flag)
    );

    // Reference clock: 100 MHz
    initial begin
        clk_ref = 0;
        #1000;
        forever #5000 clk_ref = ~clk_ref;
    end

    // Feedback clock
    initial begin
        clk_fdbck = 0;

        // Case 1: Same frequency, delayed phase
        #3000;
        forever #5000 clk_fdbck = ~clk_fdbck;
    end

    initial begin
        $display("Starting simulation...");
        $monitor("Time=%0t ref=%b fdbck=%b up=%b down=%b flag=%b data=%d",
                  $time, clk_ref, clk_fdbck, up, down, flag, data_out);

        #200000;
        $finish;
    end

endmodule