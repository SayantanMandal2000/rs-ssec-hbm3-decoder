// Miters for formal equivalence of Mod 1 (flow/equiv/run_equiv.sh).
// "mismatch" is 0 for every input iff the two implementations are equivalent
// (proved with ABC iprove, or Yosys sat -prove mismatch 0).

// (1) generated CSE bank  ==  NPOS x 2 independent constant multipliers
module miter_cse_bank #(parameter NPOS = 17) (input wire [15:0] s1, output wire mismatch);
    `include "gf16_func.vh"
    wire [16*NPOS-1:0] loc_c, mag_c, loc_r, mag_r;
    generate
        if (NPOS == 17) begin : g17
            gf16_cmul_bank_cse_p17 u_bank (.s1(s1), .loc(loc_c), .mag(mag_c));
        end else begin : g19
            gf16_cmul_bank_cse_p19 u_bank (.s1(s1), .loc(loc_c), .mag(mag_c));
        end
    endgenerate
    genvar i;
    generate
        for (i = 0; i < NPOS; i = i + 1) begin : g_ref
            gf16_cmul #(.C(gf_alpha_pow(i)))     u_loc (.a(s1), .y(loc_r[16*i +: 16]));
            gf16_cmul #(.C(gf_alpha_inv_pow(i))) u_mag (.a(s1), .y(mag_r[16*i +: 16]));
        end
    endgenerate
    assign mismatch = (loc_c != loc_r) || (mag_c != mag_r);
endmodule

// (2) whole location/magnitude block: USE_CSE=1  ==  USE_CSE=0
module miter_err_vec_gen #(parameter NPOS = 17) (input wire [15:0] s1, input wire [15:0] s2, output wire mismatch);
    wire [NPOS-1:0]    L_c, L_r;
    wire [16*NPOS-1:0] e_c, e_r;
    rs_ssec_err_vec_gen #(.K(17), .NPOS(NPOS), .USE_CSE(1)) u_cse (.s1(s1), .s2(s2), .L(L_c), .e(e_c));
    rs_ssec_err_vec_gen #(.K(17), .NPOS(NPOS), .USE_CSE(0)) u_ref (.s1(s1), .s2(s2), .L(L_r), .e(e_r));
    assign mismatch = (L_c != L_r) || (e_c != e_r);
endmodule

// (3) complete paper-wise decoder: USE_CSE=1  ==  USE_CSE=0  (304-bit input)
module miter_decoder (input wire [303:0] r, output wire mismatch);
    wire [271:0] c_c, c_r;
    wire [16:0]  L_c, L_r;
    rs_ssec_decoder #(.N(19), .K(17), .USE_CSE(1)) u_cse (.r(r), .c(c_c), .L(L_c));
    rs_ssec_decoder #(.N(19), .K(17), .USE_CSE(0)) u_ref (.r(r), .c(c_r), .L(L_r));
    assign mismatch = (c_c != c_r) || (L_c != L_r);
endmodule
