`timescale 1ps / 1fs

module Par_1_and_PIC_tb;

    // Testbench Signals
    reg clk_ref;
    reg clk_fdbck;
    wire [15:0] out;

    // ? Internal Hierarchical Probes Exposed as Local Wires
    wire up;
    wire down;
    wire tdc_input;
    wire [11:0] data_out;
    wire [12:0] error; // Exposed error wire

    // Instantiate the Device Under Test (DUT)
    Par_1_and_PIC uut (
        .clk_fdbck(clk_fdbck),
        .clk_ref(clk_ref),
        .out(out)
    );

    // ? Map Local Wires directly to the Internal Hardware Wires
    assign up        = uut.my_part_1.up;
    assign down      = uut.my_part_1.down;
    assign tdc_input = uut.my_part_1.tdc_input;
    assign data_out  = uut.my_part_1.data_out;
    assign error     = uut.error; // Probes the {flag, data_out} bus directly


    // =======================================================
    // 1. REFERENCE CLOCK (100 MHz / 10,000 ps Period)
    // =======================================================
    initial begin
        clk_ref = 0;
        // Toggles every 5,000 ps (5 ns) continuously
        forever #5000 clk_ref = ~clk_ref; 
    end

    // =======================================================
    // 2. FEEDBACK CLOCK & PHASE SHIFT CONTROL
    // =======================================================
    initial begin
        clk_fdbck = 0;
        
        // ? MANUALLY CHANGE THIS INITIAL DELAY TO TEST DIFFERENT PHASES ?
        // #1500; -> clk_fdbck starts 1,500 ps late (Ref leads)
        // #8000; -> clk_fdbck starts 8,000 ps late (Fdbck leads next cycle)
        // #0;    -> Perfectly in phase 
        #000; 
        
        // Toggles every 5,000 ps (5 ns) continuously
        forever #5000 clk_fdbck = ~clk_fdbck;
    end

    // =======================================================
    // 3. SIMULATION RUNTIME CONTROL
    // =======================================================
    initial begin
        $display("Running continuous clock simulation for Par_1_and_PIC...");
        
        // Let it run for 200,000 ps (200 ns / 20 clock cycles)
        #200000; 
        
        $display("Simulation Complete.");
        $finish; // Stops the 'forever' blocks
    end

    // =======================================================
    // 4. CONSOLE MONITOR (With Concatenated Error Tracking)
    // =======================================================
    initial begin
        $monitor("Time=%0d ps | Ref=%b | Fdbck=%b | Up=%b | Down=%b | TDC_In=%b | TDC_Data=%d | Error_Bus(Bin)=%b | PIC_Out=%d", 
                 $time, clk_ref, clk_fdbck, up, down, tdc_input, data_out, error, out);
    end

endmodule