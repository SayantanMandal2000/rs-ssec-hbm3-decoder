// ============================================================================
// rs_syndrome.v
// Fully parallel syndrome calculation (Fig. 4, "Syndrome Calculation").
//
//   S1 = r(alpha)   = sum_{i=0}^{N-1} r_i * alpha^i
//   S2 = r(alpha^2) = sum_{i=0}^{N-1} r_i * alpha^(2i)
//
// Symbol i occupies bits [16*i +: 16] of r.
//
// HORNER = 1 (default, as in the paper, Sec. IV-A: "all evaluated
//             architectures share a common block based on Horner's method"):
//     S1 = (...((r_{N-1}*a + r_{N-2})*a + r_{N-3})*a ... )*a + r_0
//     S2 = same with a^2
//   fully unrolled into one combinational stage; each step is a constant
//   multiply by alpha (resp. alpha^2) followed by a 16-bit XOR.
//
// HORNER = 0: direct form, every term r_i * alpha^i uses its own constant
//   multiplier and all terms are XOR-ed in a tree (shallower logic, same
//   function). Kept for comparison.
// ============================================================================
`timescale 1ns/1ps
module rs_syndrome #(
    parameter N      = 19,
    parameter HORNER = 1
) (
    input  wire [16*N-1:0] r,
    output reg  [15:0]     s1,
    output reg  [15:0]     s2
);
    `include "gf16_func.vh"

    integer j;

    generate
        if (HORNER) begin : g_horner
            // ---------------- Horner's method (paper) ----------------
            always @* begin
                s1 = r[16*(N-1) +: 16];
                s2 = r[16*(N-1) +: 16];
                for (j = N-2; j >= 0; j = j - 1) begin
                    s1 = gf_xtime(s1)           ^ r[16*j +: 16];  // *alpha
                    s2 = gf_xtime(gf_xtime(s2)) ^ r[16*j +: 16];  // *alpha^2
                end
            end
        end else begin : g_direct
            // ---------------- direct (unrolled) form -----------------
            wire [16*N-1:0] t1;
            wire [16*N-1:0] t2;
            genvar i;
            for (i = 0; i < N; i = i + 1) begin : g_term
                gf16_cmul #(.C(gf_alpha_pow(i)))   u_m1 (.a(r[16*i +: 16]), .y(t1[16*i +: 16]));
                gf16_cmul #(.C(gf_alpha_pow(2*i))) u_m2 (.a(r[16*i +: 16]), .y(t2[16*i +: 16]));
            end
            always @* begin
                s1 = 16'h0000;
                s2 = 16'h0000;
                for (j = 0; j < N; j = j + 1) begin
                    s1 = s1 ^ t1[16*j +: 16];
                    s2 = s2 ^ t2[16*j +: 16];
                end
            end
        end
    endgenerate
endmodule
