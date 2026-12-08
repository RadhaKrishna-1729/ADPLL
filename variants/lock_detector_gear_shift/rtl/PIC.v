`timescale 1ps / 1fs
///////////////////////////////////
module gear_shifting #(OUT_WIDTH = 4) 
    (input wire LOCK_ACHIEVED,
     output wire [OUT_WIDTH:0] KP,
     output wire [OUT_WIDTH:0] KI );
    
    parameter Kp_LO = 4'b0001;
    parameter Kp_HI = 4'b1000;
    
    parameter Ki_LO = 4'b0001;
    parameter Ki_HI = 4'b0100;

    assign KP = LOCK_ACHIEVED ? Kp_LO : Kp_HI;
    assign KI = LOCK_ACHIEVED ? Ki_LO : Ki_HI;
endmodule
///////////////////////////////////
module multiplier#(
parameter INPUT_WIDTH = 10,
parameter K_len = 4,
parameter K_float = 3
) (
    input wire [K_len-1:0] K,
    input wire signed [INPUT_WIDTH-1:0] error,
    output wire signed [INPUT_WIDTH-1:0] OUT,
    output wire overflow
);
    // Hre Kfloat extra bits are added so that right shifting by Kfloat (a part of multiplication)
    // does not remove data. eg, if Kfloat is 3 and you are giving 0111 to be multiplied by K=0100 (0.5)
    // then it first right shifts by 3, resulting in 0, so multiplying with 0 gives 0.
    localparam TOTAL_WIDTH = INPUT_WIDTH + K_float;    

    wire signed [TOTAL_WIDTH-1:0] shift_inputs [0:K_len-1];
    wire signed [TOTAL_WIDTH-1:0] adder_inputs [0:K_len-1];

    // with the addition of K_float extra bits, the right shifts essentially just introduces Kfloat extra sign bits
    // since we do not require any intermediate steps within those Kfloat sfhits, we directly assign it:
    assign shift_inputs[0] = {{K_float{error[INPUT_WIDTH-1]}}, error};
    
    assign adder_inputs[0] = shift_inputs[0] & {TOTAL_WIDTH{K[0]}};

    wire [K_len-1:1] intermediate_overflows;

    genvar i;
    generate
        for (i = 1; i < K_len; i = i + 1) begin: shifter_adder
            assign shift_inputs[i] = {shift_inputs[i - 1][TOTAL_WIDTH-2:0], 1'b0};
            wire shifter_overflow;
            assign shifter_overflow = (shift_inputs[i-1][TOTAL_WIDTH-1] ^ shift_inputs[i-1][TOTAL_WIDTH-2]) & (|K[K_len-1:i]);
            wire signed [TOTAL_WIDTH-1:0] and_gated;
            assign and_gated = shift_inputs[i] & {TOTAL_WIDTH{K[i]}};
            
            wire internal1;
            wire internal2;
            full_adder #(.INPUT_WIDTH(TOTAL_WIDTH)) adder (
                .A(adder_inputs[i-1]),
                .B(and_gated),
                .S(adder_inputs[i]),
                .Cin(1'b0),
                .CinMSB(internal1),
                .Cout(internal2)
            );
            wire adder_overflow;
            assign adder_overflow = internal1 ^ internal2;

            assign intermediate_overflows[i] = adder_overflow | shifter_overflow;
        end
    endgenerate

    // overflow protection yay :D
    assign overflow = |intermediate_overflows;

    assign OUT = adder_inputs[K_len-1][TOTAL_WIDTH-1:K_float];
endmodule

module register #(
    parameter WIDTH = 3
) (
    input wire signed [WIDTH-1:0] INP,
    input wire CLK,
    output reg signed [WIDTH-1:0] OUT
);
    initial begin
        OUT = {WIDTH{1'b0}};
    end
    
    always @(posedge CLK) begin
        OUT <= INP;
    end
endmodule

module PIC#(
    parameter INPUT_WIDTH = 5,
    parameter OUTPUT_WIDTH = 10
)(
    input wire [INPUT_WIDTH-1:0] error_flagged,
    input wire REFCLK,
    input wire LOCK_ACHIEVED,
    output wire [OUTPUT_WIDTH-1:0] OUT
);
    // convert from TDC to signed
    wire is_zero = |error_flagged[INPUT_WIDTH-2:0];
    
    wire flag = ~error_flagged[INPUT_WIDTH-1];
    wire [INPUT_WIDTH-2:0] xor_ed = error_flagged[INPUT_WIDTH-2:0] ^ {(INPUT_WIDTH-1){flag}};
    wire signed [INPUT_WIDTH-1:0] error;
    assign error[INPUT_WIDTH-1] = is_zero & flag;
    full_adder #(.INPUT_WIDTH(INPUT_WIDTH-1)) complement (
        .A(xor_ed),
        .B({(INPUT_WIDTH-1){1'b0}}),
        .Cin(flag),
        .S(error[INPUT_WIDTH-2:0])
    );

    // pad the error with zeroes to match output width
    wire signed [OUTPUT_WIDTH-1:0] extended_err = error;


    // accumulator / integrator

   wire signed [OUTPUT_WIDTH-1:0] accumulated;
   wire signed [OUTPUT_WIDTH-1:0] internal_wire_1;

   wire internalOverflow1;
   wire internalOverflow2;
   full_adder #(.INPUT_WIDTH(OUTPUT_WIDTH)) integrator_adder (
       .A(accumulated),
       .B(extended_err),
       .Cin(1'b0),
       .S(internal_wire_1),
       .Cout(internalOverflow1),
       .CinMSB(internalOverflow2)
   );

   // overflow prot AAAAAAA
   wire acc_overflow;
   assign acc_overflow = internalOverflow1 ^ internalOverflow2;

   wire signed [OUTPUT_WIDTH-1:0] acc_saturation;
   assign acc_saturation = {accumulated[OUTPUT_WIDTH-1], {(OUTPUT_WIDTH-1){~accumulated[OUTPUT_WIDTH-1]}}};


    wire signed [OUTPUT_WIDTH-1:0] internal_wire_2;
    assign internal_wire_2 = ({OUTPUT_WIDTH{acc_overflow}}  & acc_saturation) | 
                             ({OUTPUT_WIDTH{~acc_overflow}} & internal_wire_1);
    register #(.WIDTH(OUTPUT_WIDTH)) integrator_reg (
       .INP(internal_wire_2),
       .OUT(accumulated),
       .CLK(REFCLK)
   );

   // proportional and integral
    wire signed [OUTPUT_WIDTH-1:0] PR_OUT;
    wire signed [OUTPUT_WIDTH-1:0] ING_OUT;

    wire PR_OVERFLOW;
    wire ING_OVERFLOW;

    wire [3:0] Kp;
    wire [3:0] Ki;
    gear_shifting #(.OUT_WIDTH(4)) gear (.LOCK_ACHIEVED(LOCK_ACHIEVED), .KP(Kp), .KI(Ki));
    
    // CHANGE KP AND KI HERE
    multiplier #(.INPUT_WIDTH(OUTPUT_WIDTH), .K_len(4), .K_float(1)) proportional (
        .K(Kp),
        .error(extended_err),
        .OUT(PR_OUT),
        .overflow(PR_OVERFLOW)
    );

    multiplier #(.INPUT_WIDTH(OUTPUT_WIDTH), .K_len(4), .K_float(4)) integral (
        .K(Ki),
        .error(accumulated),
        .OUT(ING_OUT),
        .overflow(ING_OVERFLOW)
    );

    wire [OUTPUT_WIDTH-1:0] OUT_SIGNED;

    full_adder #(.INPUT_WIDTH(OUTPUT_WIDTH)) adder (
        .A(PR_OUT),
        .B(ING_OUT),
        .Cin(1'b0),
        .S(OUT_SIGNED)
    );
    wire final_adder_overflow;
    assign final_adder_overflow = (PR_OUT[OUTPUT_WIDTH-1] ^~ ING_OUT[OUTPUT_WIDTH-1]) & (PR_OUT[OUTPUT_WIDTH-1] ^ OUT_SIGNED[OUTPUT_WIDTH-1]);


    // even more overflow protection meow
    wire master_overflow = final_adder_overflow | PR_OVERFLOW | ING_OVERFLOW;
    wire master_sign;
    assign master_sign = (PR_OVERFLOW & extended_err[OUTPUT_WIDTH-1]) |
                         (~PR_OVERFLOW & ING_OVERFLOW & accumulated[OUTPUT_WIDTH-1]) |
                         (~PR_OVERFLOW & ~ING_OVERFLOW & final_adder_overflow & PR_OUT[OUTPUT_WIDTH-1]);


    wire signed [OUTPUT_WIDTH-1:0] master_saturation_dco;
    assign master_saturation_dco = {OUTPUT_WIDTH{~master_sign}};
    
    // convert from signed to dco
    wire [OUTPUT_WIDTH-1:0] OUT_dco;
    assign OUT_dco = {~OUT_SIGNED[OUTPUT_WIDTH-1], OUT_SIGNED[OUTPUT_WIDTH-2:0]};
    assign OUT = ({OUTPUT_WIDTH{master_overflow}} & master_saturation_dco) | ({OUTPUT_WIDTH{~master_overflow}} & OUT_dco);
endmodule
