`timescale 1ps / 1fs

module fifo1 #(parameter DSIZE = 8,
 parameter ASIZE = 8)
 (output [DSIZE-1:0] rdata,
    output wfull,
    output rempty,
    input [DSIZE-1:0] wdata,
    input winc, wclk, wrst_n,
    input rinc, rclk, rrst_n,
    input lock); // <-- Added lock input from ADPLL
    
     wire [ASIZE-1:0] waddr, raddr;
     wire [ASIZE:0] wptr, rptr, wq2_rptr, rq2_wptr;
     
     // Gate the enable signals. 
     // If lock is 0, these are forced to 0, preventing any memory writes or pointer increments.
     wire winc_gated = winc & lock;
     wire rinc_gated = rinc & lock;

     sync_r2w sync_r2w (.wq2_rptr(wq2_rptr), .rptr(rptr),
            .wclk(wclk), .wrst_n(wrst_n));
            
     sync_w2r sync_w2r (.rq2_wptr(rq2_wptr), .wptr(wptr),
            .rclk(rclk), .rrst_n(rrst_n));
            
     fifo_mem #(DSIZE, ASIZE) fifomem
         (.rdata(rdata), .wdata(wdata),
         .waddr(waddr), .raddr(raddr),
         .wclken(winc_gated), .wfull(wfull),   // <-- Replaced winc with winc_gated
         .wclk(wclk));
         
     rptr_empty #(ASIZE) rptr_empty
     (.rempty(rempty),
         .raddr(raddr),
         .rptr(rptr), .rq2_wptr(rq2_wptr),
         .rinc(rinc_gated), .rclk(rclk),       // <-- Replaced rinc with rinc_gated
         .rrst_n(rrst_n));
         
     wptr_full #(ASIZE) wptr_full
        (.wfull(wfull), .waddr(waddr),
        .wptr(wptr), .wq2_rptr(wq2_rptr),
        .winc(winc_gated), .wclk(wclk),        // <-- Replaced winc with winc_gated
        .wrst_n(wrst_n));
        
endmodule