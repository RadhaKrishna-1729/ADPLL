`timescale 1ps / 1fs

module tb_fifo1;

  // --------------------------------------------------------
  // Parameters 
  // --------------------------------------------------------
  parameter DSIZE = 8;
  parameter ASIZE = 8;

  // --------------------------------------------------------
  // DUT Signals
  // --------------------------------------------------------
  wire [DSIZE-1:0] rdata;
  wire             wfull;
  wire             rempty;
  
  reg  [DSIZE-1:0] wdata;
  reg              winc;
  reg              wclk;
  reg              wrst_n;
  
  reg              rinc;
  reg              rclk;
  reg              rrst_n;

  // --------------------------------------------------------
  // Instantiate the Top-Level FIFO wrapper[cite: 1]
  // --------------------------------------------------------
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

  // --------------------------------------------------------
  // Clock Generation
  // --------------------------------------------------------
  
  // wclk: 2 GHz = 500 ps period -> toggle every 250 ps
  initial wclk = 0;
  always #250 wclk = ~wclk;

  // rclk: 100 MHz = 10,000 ps period -> toggle every 5000 ps
  initial rclk = 0;
  always #5000 rclk = ~rclk;

  // --------------------------------------------------------
  // Stimulus / Test Sequence
  // --------------------------------------------------------
  initial begin
    // 1. Initialize Inputs
    wrst_n = 0;
    rrst_n = 0;
    winc   = 0;
    rinc   = 0;
    wdata  = 0;

    // 2. Apply Asynchronous Reset
    // Hold resets low for a safe duration before releasing them.
    #20000; 
    wrst_n = 1;
    rrst_n = 1;
    
    // Wait for the design to stabilize after reset removal
    #20000;

    // 3. Fast Write Burst (2 GHz Domain)
    // We will write 4 bytes of data into the FIFO quickly.
    @(negedge wclk);
    winc = 1; wdata = 8'hAA; 
    
    @(negedge wclk);
    winc = 1; wdata = 8'hBB; 
    
    @(negedge wclk);
    winc = 1; wdata = 8'hCC; 
    
    @(negedge wclk);
    winc = 1; wdata = 8'hDD; 
    
    @(negedge wclk);
    winc = 0; wdata = 8'h00; 

    // 4. Wait for Synchronization
    // The write pointer needs time to pass through the 2-FF 
    // synchronizers into the 100 MHz read clock domain[cite: 1].
    #30000; 

    // 5. Slow Read Burst (100 MHz Domain)
    // Read the 4 bytes back out of the FIFO.
    @(negedge rclk);
    rinc = 1; 
    
    @(negedge rclk); 
    @(negedge rclk); 
    @(negedge rclk); 
    @(negedge rclk); 
    
    rinc = 0; 

    // 6. Finish Simulation
    #50000;
    $display("Simulation Complete.");
    $finish;
  end

  // --------------------------------------------------------
  // Monitor Outputs
  // --------------------------------------------------------
  initial begin
    $monitor("Time: %0t ps | wclk: %b | winc: %b | wdata: %h | wfull: %b || rclk: %b | rinc: %b | rdata: %h | rempty: %b", 
             $time, wclk, winc, wdata, wfull, rclk, rinc, rdata, rempty);
  end

endmodule