`timescale 1ns / 1ps

module Part_1_tb;

    // Inputs to DUT
    reg clk_ref;
    reg clk_fdbck;

    // Outputs from DUT
    // (Updated to 12 bits to handle up to 2048 TDC stages)
    wire [11:0] data_out; 
    wire up;
    wire down;
    wire flag;

    // Instantiate the Design Under Test (DUT)
    Part_1 dut (
        .clk_fdbck(clk_fdbck),
        .clk_ref(clk_ref),
        .data_out(data_out),
        .up(up),
        .down(down),
        .flag(flag)
    );

    // ---------------------------------------------------------
    // Reference Clock Generation: 100 MHz (10 ns period)
    // ---------------------------------------------------------
    initial begin
        clk_ref = 0;
        #2; // Initial offset: First posedge happens at 7ns
        forever #5 clk_ref = ~clk_ref;
    end

    // ---------------------------------------------------------
    // Feedback Clock Generation & Phase Sweeping
    // ---------------------------------------------------------
    initial begin
        clk_fdbck = 0;

        // Test 1: clk_fdbck leads by 2ns 
        // (clk_fdbck posedge at 5ns, clk_ref posedge at 7ns)
        #0; 
        repeat(20) #5 clk_fdbck = ~clk_fdbck; // Run for 10 full clock cycles (100ns)
        
        // Test 2: Shift phase so clk_fdbck leads by 4ns
        // Pause clk_fdbck for an extra 2ns before resuming the 100 MHz toggling
        #2; 
        repeat(20) #5 clk_fdbck = ~clk_fdbck; // Run for another 100ns
        
        // Test 3: Shift phase so clk_fdbck leads by 6ns
        #2;
        repeat(20) #5 clk_fdbck = ~clk_fdbck; // Run for another 100ns
        
        // Test 4: Shift phase so clk_fdbck leads by 8ns
        #2;
        forever #5 clk_fdbck = ~clk_fdbck;    // Let it run until the simulation finishes
    end

    // ---------------------------------------------------------
    // Monitor and Simulation Control
    // ---------------------------------------------------------
    initial begin
        $display("Starting PFD + TDC linearity simulation...");
        
        // Print values to the console whenever they change
        $monitor("Time=%0t | ref=%b fdbck=%b | up=%b down=%b | data_out(hex)=%h data_out(dec)=%d",
                  $time, clk_ref, clk_fdbck, up, down, data_out, data_out);

        // Run simulation long enough to capture all the phase sweeps
        #800;
        $display("Simulation complete.");
        $finish;
    end

endmodule