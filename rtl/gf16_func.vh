// ============================================================================
// gf16_func.vh
// GF(2^16) helper functions, used ONLY at elaboration time (constant
// functions) to compute the decoder's fixed constants alpha^i, alpha^-i and
// the encoder constants. No LUTs and no general multipliers are built from
// these functions.
//
// Field: GF(2^16), primitive polynomial p(x) = x^16 + x^12 + x^3 + x + 1
//        (0x1100B), alpha = x = 16'h0002.
//
// Include this file INSIDE a module body (once per module).
//
// To use a different primitive polynomial (e.g. the one in JESD238), define
// GF16_POLY as a 17-bit value, for example in Vivado:
//   Settings > General > Verilog options > Defines:  GF16_POLY=17'h1002D
// and regenerate the test vectors with gen_vectors.py --poly <same value>.
// ============================================================================

`ifdef GF16_POLY
localparam [16:0] GF_POLY = `GF16_POLY;
`else
localparam [16:0] GF_POLY = 17'h1100B;
`endif

// a * alpha
// (function locals are prefixed f_ so they never hide a port or signal of the
//  module that includes this file - Verilator VARHIDDEN)
function [15:0] gf_xtime;
    input [15:0] f_a;
    begin
        gf_xtime = {f_a[14:0], 1'b0} ^ (f_a[15] ? GF_POLY[15:0] : 16'h0000);
    end
endfunction

// general a * b (only called on constants)
function [15:0] gf_mul;
    input [15:0] f_a;
    input [15:0] f_b;
    integer f_k;
    reg [15:0] f_acc, f_t;
    begin
        f_acc = 16'h0000;
        f_t   = f_a;
        for (f_k = 0; f_k < 16; f_k = f_k + 1) begin
            if (f_b[f_k]) f_acc = f_acc ^ f_t;
            f_t = gf_xtime(f_t);
        end
        gf_mul = f_acc;
    end
endfunction

// alpha^e, e in 0..65535 (square-and-multiply)
function [15:0] gf_alpha_pow;
    input [31:0] f_e;
    integer f_k;
    reg [15:0] f_r, f_b;
    reg [31:0] f_ee;
    begin
        f_ee = f_e % 65535;
        f_r  = 16'h0001;
        f_b  = 16'h0002;
        for (f_k = 0; f_k < 16; f_k = f_k + 1) begin
            if (f_ee[f_k]) f_r = gf_mul(f_r, f_b);
            f_b = gf_mul(f_b, f_b);
        end
        gf_alpha_pow = f_r;
    end
endfunction

// alpha^-i
function [15:0] gf_alpha_inv_pow;
    input [31:0] f_i;
    begin
        gf_alpha_inv_pow = gf_alpha_pow(65535 - (f_i % 65535));
    end
endfunction

// a^-1 = a^(2^16 - 2)
function [15:0] gf_inv;
    input [15:0] f_a;
    integer f_k;
    reg [15:0] f_r, f_b;
    reg [15:0] f_e;
    begin
        f_e = 16'hFFFE;
        f_r = 16'h0001;
        f_b = f_a;
        for (f_k = 0; f_k < 16; f_k = f_k + 1) begin
            if (f_e[f_k]) f_r = gf_mul(f_r, f_b);
            f_b = gf_mul(f_b, f_b);
        end
        gf_inv = f_r;
    end
endfunction
