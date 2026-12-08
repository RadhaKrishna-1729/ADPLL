`timescale 1ns / 1ps

module tb_PFD_continuous;

    // Testbench Signals
    reg clk_ref;
    reg clk_fdbck;
    wire up;
    wire down;
    wire flag;
    wire tdc_input;
    

    // Instantiate the Device Under Test (DUT)
    PFD uut (
        .clk_fdbck(clk_fdbck),
        .clk_ref(clk_ref),
        .up(up),
        .down(down),
        .flag(flag),
        .tdc_input(tdc_input)
    );

    // =======================================================
    // 1. REFERENCE CLOCK (100 MHz / 10ns Period)
    // =======================================================
    initial begin
        clk_ref = 0;
        #0;
        // Toggles every 5ns continuously
        forever #5 clk_ref = ~clk_ref; 
    end

    // =======================================================
    // 2. FEEDBACK CLOCK & PHASE SHIFT CONTROL
    // =======================================================
    initial begin
        clk_fdbck = 0;
        
        // ?? CHANGE THIS NUMBER TO TEST DIFFERENT PHASES ??
        // #2 -> clk_fdbck starts 2ns late (Ref leads -> UP pulses)
        // #8 -> clk_fdbck starts 8ns late (Fdbck leads -> DOWN pulses)
        // #0 -> Perfectly in phase (Locked -> tiny reset blips)
        #2; 
        
        // Toggles every 5ns continuously
        forever #5 clk_fdbck = ~clk_fdbck;
    end

    // =======================================================
    // 3. SIMULATION RUNTIME CONTROL
    // =======================================================
    initial begin
        $display("Running continuous clock simulation...");
        
        // Let the clocks run for 100ns (about 10 full clock cycles)
        #100; 
        
        $display("Simulation Complete.");
        $finish; // Stops the 'forever' blocks
    end

    // Optional: For GTKWave users
    initial begin
        $dumpfile("pfd_continuous.vcd");
        $dumpvars(0, tb_PFD_continuous);
    end

endmodule