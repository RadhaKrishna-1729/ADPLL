`timescale 1ps / 1fs
//module tb_top_module();

//    parameter CLK_REF_HALF_PERIOD = 5000;
//    parameter SIM_RUN_TIME        = 15000000; 

//    reg clk_ref;
//    wire clk_adpll;
//    integer csv_file;
//    integer period_file;

//    // 1. Instantiate the Unit Under Test (UUT)
//    top_module uut (
//        .clk_ref(clk_ref),
//        .clk_adpll(clk_adpll)
//    );

//    // 2. 100 MHz Reference Clock Generator
//    initial begin
//        clk_ref = 0;
//        #12;
//        forever #CLK_REF_HALF_PERIOD clk_ref = ~clk_ref;
//    end

//    // 3. One-time kickstart for the ring oscillator's feedback loop
//    initial begin
//        wait (^uut.ring_osc.index !== 1'bx);
//        force uut.ring_osc.RO[0] = 1'b0;
//        #(uut.ring_osc.index + 5);
//        release uut.ring_osc.RO[0];

//        $display("Ring oscillator seeded at t=%0t ps (index=%0d). Running free from here.",
//                  $time, uut.ring_osc.index);
//    end

//    time last_edge_time = 0;
//    time current_period = 0;

//    // 4. Main simulation control
//    initial begin
//        period_file = $fopen("dco_periods.txt", "w");
//        csv_file = $fopen("adpll_system_data.csv", "w");
//        $fdisplay(csv_file, "Time_ps,clk_ref,clk_adpll,dwc_out,clk_fdbck");
//        $fflush(csv_file); 

//        $display("Starting Simulation. Ring oscillator running structurally, no clock faking.");

//        #(SIM_RUN_TIME);

//        $display("Simulation finished.");
//        $fflush(csv_file); 
//        $fflush(period_file); // Flush period data to disk
//        $fclose(csv_file);
//        $fclose(period_file); 
//        $finish;
//    end

//    // 5. Trace Logger
//    always @(clk_ref or clk_adpll or uut.out or uut.clk_fdbck) begin
//        if ($time > 0) begin
//            $fdisplay(csv_file, "%0d,%b,%b,%d,%b",
//                      $time, clk_ref, clk_adpll, uut.out, uut.clk_fdbck);
//            $fflush(csv_file); 
//        end
//    end

//    // DCO Period Logger for FFT Analysis
//    always @(posedge clk_adpll) begin
//        if (last_edge_time > 0) begin
//            current_period = $time - last_edge_time;
//            $fdisplay(period_file, "%0d", current_period);
//        end
//        last_edge_time = $time;
//    end

//    // 6. Waveform Generation
//    // initial begin
//    //     $dumpfile("tb_top_module.vcd");
//    //     $dumpvars(0, tb_top_module);
//    // end

//endmodule

`timescale 1ps/1fs

module tb_top_module();

    parameter CLK_REF_HALF_PERIOD = 50000;
    parameter SIM_RUN_TIME        = 10000000000; // Increased to 100 �s for high-res FFT!

    reg clk_ref;
    wire clk_adpll;
    integer csv_file;
    integer period_file;
    integer dsm_file;
    initial dsm_file = $fopen("dsm_output.txt", "w");

    // 1. Instantiate Unit Under Test
    top_module uut (
        .clk_ref(clk_ref),
        .clk_adpll(clk_adpll)
    );

    // 2. 100 MHz Reference Clock Generator
    initial begin
        clk_ref = 0;
        #10;
        forever #CLK_REF_HALF_PERIOD clk_ref = ~clk_ref;
    end

    // always @(posedge uut.clk_fdbck) begin
    //     $fdisplay(dsm_file, "%0d", uut.fracacc.Y);
    //     $fflush(dsm_file);
    // end

    // 3. Kickstart Ring Oscillator
    // initial begin
    //     wait (^uut.ring_osc.index !== 1'bx);
    //     force uut.ring_osc.RO[0] = 1'b0;
    //     #(uut.ring_osc.index*150 + 150);
    //     release uut.ring_osc.RO[0];
    //     // force uut.ring_osc.stage_out[0] = 1'b1;
    //     // #(66*150);
    //     // release uut.ring_osc.stage_out[0];

    //     $display("Ring oscillator seeded at t=%0t ps. Running free.", $time);
    // end
    // kick kick start it.

    real last_edge_time = 0.0;
    real current_period = 0.0;

    // 4. Main simulation control
    initial begin
        period_file = $fopen("dco_periods.txt", "w");
        csv_file    = $fopen("adpll_system_data.csv", "w");
        $fdisplay(csv_file, "Time_ps,clk_ref,clk_adpll,dwc_out,clk_fdbck");

        $display("Starting Simulation. Running for %0d ps...", SIM_RUN_TIME);

        #(SIM_RUN_TIME);

        $display("Simulation finished.");
        $fflush(csv_file); 
        $fflush(period_file);
        $fflush(dsm_file);
        $fclose(csv_file);
        $fclose(period_file);
        $fclose(dsm_file); 
        $finish;
    end
    
    always @(clk_ref or clk_adpll or uut.out or uut.clk_fdbck) begin
        if ($time > 0) begin
            $fdisplay(csv_file, "%0d,%b,%b,%d,%b",
                      $time, clk_ref, clk_adpll, uut.out, uut.clk_fdbck);
            $fflush(csv_file);
        end
    end

    always @(posedge clk_adpll) begin
        if (last_edge_time > 0.0) begin
            current_period = $realtime - last_edge_time;
            $fdisplay(period_file, "%.4f", current_period); // Logs sub-ps precision!
            $fflush(period_file);
        end
        last_edge_time = $realtime;
    end

endmodule