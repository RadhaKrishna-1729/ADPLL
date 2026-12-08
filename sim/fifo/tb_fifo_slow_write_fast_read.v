`timescale 1ps / 1fs

module tb_fifo1;

    // Parameters
    parameter DSIZE = 8;
    parameter ASIZE = 8;

    // DUT Signals
    wire [DSIZE-1:0] rdata;
    wire wfull;
    wire rempty;

    reg [DSIZE-1:0] wdata;
    reg winc;
    reg wclk;
    reg wrst_n;

    reg rinc;
    reg rclk;
    reg rrst_n;

    // Instantiate the FIFO DUT (Device Under Test)
    fifo1 #(
        .DSIZE(DSIZE),
        .ASIZE(ASIZE)
    ) dut (
        .rdata(rdata),
        .wfull(wfull),
        .rempty(rempty),
        .wdata(wdata),
        .winc(winc),
        .wclk(wclk),
        .wrst_n(wrst_n),
        .rinc(rinc),
        .rclk(rclk),
        .rrst_n(rrst_n)
    );

    // ==========================================
    // Clock Generation
    // ==========================================
    
    // 100 MHz Write Clock -> 10ns (10,000ps) period -> toggles every 5,000ps
    initial begin
        wclk = 0;
        forever #5000 wclk = ~wclk;
    end

    // 2 GHz Read Clock -> 0.5ns (500ps) period -> toggles every 250ps
    initial begin
        rclk = 0;
        forever #250 rclk = ~rclk;
    end

    // ==========================================
    // Stimulus & Reset Logic
    // ==========================================
    initial begin
        // Initialize inputs
        winc   = 0;
        wdata  = 0;
        wrst_n = 0;
        
        rinc   = 0;
        rrst_n = 0;

        // Hold reset for a while, then release asynchronously
        #20000;
        wrst_n = 1;
        rrst_n = 1;
        
        // Wait for synchronizers to settle
        #20000;

        // --- Write Sequence ---
        // Write a few pieces of data into the FIFO
        @(negedge wclk);
        winc  = 1;
        wdata = 8'hA1;
        
        @(negedge wclk);
        wdata = 8'hB2;
        
        @(negedge wclk);
        wdata = 8'hC3;
        
        @(negedge wclk);
        wdata = 8'hD4;

        @(negedge wclk);
        winc  = 0; // Stop writing
        
        // Wait for operations to complete before finishing
        #50000;
        $finish;
    end

    // --- Read Sequence (Automatic) ---
    // Because the read clock is 20x faster than the write clock, 
    // the FIFO will be emptied almost immediately after data propagates.
    always @(negedge rclk) begin
        if (!rrst_n) begin
            rinc <= 0;
        end else begin
            if (!rempty) begin
                rinc <= 1; // Assert read enable if FIFO has data
            end else begin
                rinc <= 0;
            end
        end
    end

    // ==========================================
    // Monitor
    // ==========================================
    initial begin
        $monitor("Time=%0t ps | W_CLK=%b W_EN=%b W_DATA=%h FULL=%b | R_CLK=%b R_EN=%b R_DATA=%h EMPTY=%b", 
                 $time, wclk, winc, wdata, wfull, rclk, rinc, rdata, rempty);
    end

    // Optional: Dump waveforms for viewing in GTKWave/ModelSim
    initial begin
        $dumpfile("fifo1_tb.vcd");
        $dumpvars(0, tb_fifo1);
    end

endmodule