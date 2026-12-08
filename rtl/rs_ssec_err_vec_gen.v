// ============================================================================
// rs_ssec_err_vec_gen.v
// "Error Vector Generation" unit (Kwon et al., IEEE TVLSI 2026, Figs. 4-6)
//
// Fig. 5 - error-location vector, eq. (3):  S2 = X1 * S1
//     l_i = NOR( S1 * alpha^i  XOR  S2 ),        i = 0 .. NPOS-1
// Fig. 6 - error magnitude, eq. (4):        E1 = S1 * X1^-1
//     e_i = l_i AND ( S1 * alpha^-i ),            i = 0 .. NPOS-1
//
// NPOS = K = 17 (default) is the paper's 17-way search: 34 constants
// (midsem slides 5-6). NPOS = N = 19 also locates the two parity symbols.
//
// USE_CSE = 0 : one gf16_cmul per constant (paper mapping, 34 networks)
// USE_CSE = 1 : Modification 1 (midsem slides 10, 17) - all constant products
//               come from ONE shared XOR network found by common-subexpression
//               elimination (gf16_cmul_bank_cse_p17/p19.v, generated and
//               exhaustively verified by gen_cse_bank.py). Same function.
//               Falls back to USE_CSE = 0 automatically if no generated bank
//               matches NPOS or the field polynomial.
//
// One-hot note: with a literal NOR an error-free word (S1 = S2 = 0) sets every
// l_i. e(x) is still 0 then, so the data path uses the raw l_i exactly as in
// Fig. 6, and only the L output is qualified with (S1 != 0).
// ============================================================================
`timescale 1ns/1ps
module rs_ssec_err_vec_gen #(
    parameter K       = 17,
    parameter NPOS    = K,       // positions searched (17 = paper)
    parameter USE_CSE = 0
) (
    input  wire [15:0]        s1,
    input  wire [15:0]        s2,
    output wire [NPOS-1:0]    L,      // one-hot error-location vector (0 = none)
    output wire [16*NPOS-1:0] e       // error vector for positions 0..NPOS-1
);
    `include "gf16_func.vh"

    wire [NPOS-1:0]    l_raw;          // literal Fig. 5 NOR outputs
    wire               s1_nz = |s1;
    wire [16*NPOS-1:0] loc_all;        // S1 * alpha^i
    wire [16*NPOS-1:0] mag_all;        // S1 * alpha^-i

    localparam BANK_OK = (USE_CSE != 0) && (GF_POLY == 17'h1100B) && (NPOS == 17 || NPOS == 19);

    genvar i;
    generate
        if (BANK_OK && NPOS == 17) begin : g_cse17
            gf16_cmul_bank_cse_p17 u_bank (.s1(s1), .loc(loc_all), .mag(mag_all));
        end else if (BANK_OK && NPOS == 19) begin : g_cse19
            gf16_cmul_bank_cse_p19 u_bank (.s1(s1), .loc(loc_all), .mag(mag_all));
        end else begin : g_indiv
            for (i = 0; i < NPOS; i = i + 1) begin : g_mul
                gf16_cmul #(.C(gf_alpha_pow(i)))     u_loc (.a(s1), .y(loc_all[16*i +: 16]));
                gf16_cmul #(.C(gf_alpha_inv_pow(i))) u_mag (.a(s1), .y(mag_all[16*i +: 16]));
            end
        end

        for (i = 0; i < NPOS; i = i + 1) begin : g_sym
            // Fig. 5 : constant multiplier + adder (XOR) + NOR
            assign l_raw[i] = ~|(loc_all[16*i +: 16] ^ s2);
            assign L[i]     = l_raw[i] & s1_nz;
            // Fig. 6 : constant multiplier + AND gate
            assign e[16*i +: 16] = mag_all[16*i +: 16] & {16{l_raw[i]}};
        end
    endgenerate
endmodule
