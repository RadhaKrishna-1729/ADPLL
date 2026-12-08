`timescale 1ps / 1fs

module freq_div(
    input f_in,
    output f_out
);
    
    wire [3:0] q;
    wire q_out;

    wire [3:0] d;
    wire d_out;

    wire not_q2, not_q1, not_q0;
    wire is_9, not_is_9;
    wire and_10, and_210;
    wire xor_1, xor_2, xor_3;

    not n1 (not_q2, q[2]);
    not n2 (not_q1, q[1]);
    and a1 (is_9, q[3], not_q2, not_q1, q[0]); 
    not n3 (not_is_9, is_9);

    not n4 (not_q0, q[0]);

    and a2 (d[0], not_q0, not_is_9);

    xor x1 (xor_1, q[1], q[0]);
    and a3 (d[1], xor_1, not_is_9);

    and a4 (and_10, q[1], q[0]);
    xor x2 (xor_2, q[2], and_10);
    and a5 (d[2], xor_2, not_is_9);

    and a6 (and_210, q[2], and_10);
    xor x3 (xor_3, q[3], and_210);
    and a7 (d[3], xor_3, not_is_9);

    xor x4 (d_out, is_9, q_out);

    d_ff ff0 (.d(d[0]), .clk(f_in), .q(q[0]));
    d_ff ff1 (.d(d[1]), .clk(f_in), .q(q[1]));
    d_ff ff2 (.d(d[2]), .clk(f_in), .q(q[2]));
    d_ff ff3 (.d(d[3]), .clk(f_in), .q(q[3]));
    
    d_ff ff_out (.d(d_out), .clk(f_in), .q(q_out));

    assign f_out = q_out;

endmodule
