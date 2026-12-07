// ============================================================================
// gf16_cmul.v
// Constant-coefficient GF(2^16) multiplier:  y = a * C
//
// Column k of the 16x16 multiplication matrix is C*alpha^k, which is a
// constant. Each output bit is therefore an XOR of a fixed subset of input
// bits -> the synthesizer reduces this block to a small XOR network.
// This is the "constant multiplier" the paper uses instead of inverse LUTs.
// ============================================================================
`timescale 1ns/1ps
module gf16_cmul #(
    parameter [15:0] C = 16'h0001
) (
    input  wire [15:0] a,
    output reg  [15:0] y
);
    `include "gf16_func.vh"

    integer    k;
    reg [15:0] col;

    always @* begin
        y   = 16'h0000;
        col = C;
        for (k = 0; k < 16; k = k + 1) begin
            y   = y ^ (col & {16{a[k]}});
            col = gf_xtime(col);
        end
    end
endmodule
