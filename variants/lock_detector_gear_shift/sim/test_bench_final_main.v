`timescale 1ps / 1fs

module tb_top_module();

    // 100 MHz Reference Clock Setup (Period = 10000 ps -> Half = 5000 ps)
    parameter CLK_REF_HALF_PERIOD = 5000;
    parameter SIM_RUN_TIME        = 15000000; // NOTE: this is 15 us, not the
                                               // "5 us" the original comment
                                               // claimed -- 15_000_000 ps =
                                               // 15_000 ns = 15 us. Set this to
                                               // 5000000 instead if 5 us was
                                               // actually what you wanted.

    reg clk_ref;
    wire clk_adpll;
    integer csv_file;

    // 1. Instantiate the Unit Under Test (UUT)
    top_module uut (
        .clk_ref(clk_ref),
        .clk_adpll(clk_adpll)
    );

    // 2. 100 MHz Reference Clock Generator
    initial begin
        clk_ref = 0;
        #4736;
        forever #CLK_REF_HALF_PERIOD clk_ref = ~clk_ref;
    end

    // 3. One-time kickstart for the ring oscillator's feedback loop.
    //
    //    RO[0] powers up as X, and NOT(X) is X, so the entire 511-stage
    //    chain sits at X forever unless something breaks the symmetry once.
    //    A real chip gets that nudge from thermal/supply noise; in
    //    simulation we give it a single explicit seed and then hand control
    //    straight back to the real gates. f_dco is never touched directly --
    //    it's driven purely by `assign f_dco = RO[0];` inside ring_osc,
    //    exactly as in the actual design.
    //
    //    The seed is held for (index + margin) ps so a real 0/1 wavefront
    //    has time to ripple all the way out to the feedback tap (RO[index])
    //    before we let go. Release earlier than that and feedback_tap is
    //    still X, which just re-injects X back into RO[0] and stalls the
    //    ring again.
    initial begin
        // If dwc/index never resolves, this wait hangs forever -- that's a
        // sign top_module isn't initializing its DCO control word, which
        // needs fixing in top_module itself, not worked around here.
        wait (^uut.ring_osc.index !== 1'bx);
        // #100;
        force uut.ring_osc.RO[0] = 1'b0;
        #(uut.ring_osc.index + 5);
        release uut.ring_osc.RO[0];

        $display("Ring oscillator seeded at t=%0t ps (index=%0d). Running free from here.",
                  $time, uut.ring_osc.index);
    end

    // 4. Main simulation control
    initial begin
        csv_file = $fopen("adpll_system_data.csv", "w");
        $fdisplay(csv_file, "Time_ps,clk_ref,clk_adpll,dwc_out,clk_fdbck");
        $fflush(csv_file); // Ensure header writes immediately

        $display("Starting Simulation. Ring oscillator running structurally, no clock faking.");

        #(SIM_RUN_TIME);

        $display("Simulation finished.");
        $fflush(csv_file); // Flush remaining buffer data before closing!
        $fclose(csv_file);
        $finish;
    end

    // 5. Trace Logger
    always @(clk_ref or clk_adpll or uut.out or uut.clk_fdbck) begin
        if ($time > 0) begin
            $fdisplay(csv_file, "%0d,%b,%b,%d,%b",
                      $time, clk_ref, clk_adpll, uut.out, uut.clk_fdbck);
            $fflush(csv_file); // Force data onto the disk on every toggle
        end
    end

    // 6. Waveform Generation
    //
    //    NOTE: $dumpvars(0, tb_top_module) recursively dumps every signal,
    //    including all 511 RO[] bits -- which now genuinely toggle near
    //    2 GHz for the full SIM_RUN_TIME, instead of sitting frozen the way
    //    they did under the old force. Expect a much larger .vcd than the
    //    faked version produced. If file size or dump time becomes a
    //    problem, scope this down to just what you actually need, e.g.:
    //
    //      $dumpvars(0, clk_ref, clk_adpll, uut.out, uut.clk_fdbck,
    //                   uut.ring_osc.f_dco, uut.ring_osc.index);
    //
    //initial begin
      //  $dumpfile("tb_top_module.vcd");
        //$dumpvars(0, tb_top_module);
    //end

endmodule