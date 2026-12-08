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
function [15:0] gf_xtime;
    input [15:0] a;
    begin
        gf_xtime = {a[14:0], 1'b0} ^ (a[15] ? GF_POLY[15:0] : 16'h0000);
    end
endfunction

// general a * b (only called on constants)
function [15:0] gf_mul;
    input [15:0] a;
    input [15:0] b;
    integer k;
    reg [15:0] acc, t;
    begin
        acc = 16'h0000;
        t   = a;
        for (k = 0; k < 16; k = k + 1) begin
            if (b[k]) acc = acc ^ t;
            t = gf_xtime(t);
        end
        gf_mul = acc;
    end
endfunction

// alpha^e, e in 0..65535 (square-and-multiply)
function [15:0] gf_alpha_pow;
    input [31:0] e;
    integer k;
    reg [15:0] r, b;
    reg [31:0] ee;
    begin
        ee = e % 65535;
        r  = 16'h0001;
        b  = 16'h0002;
        for (k = 0; k < 16; k = k + 1) begin
            if (ee[k]) r = gf_mul(r, b);
            b = gf_mul(b, b);
        end
        gf_alpha_pow = r;
    end
endfunction

// alpha^-i
function [15:0] gf_alpha_inv_pow;
    input [31:0] i;
    begin
        gf_alpha_inv_pow = gf_alpha_pow(65535 - (i % 65535));
    end
endfunction

// a^-1 = a^(2^16 - 2)
function [15:0] gf_inv;
    input [15:0] a;
    integer k;
    reg [15:0] r, b;
    reg [15:0] e;
    begin
        e = 16'hFFFE;
        r = 16'h0001;
        b = a;
        for (k = 0; k < 16; k = k + 1) begin
            if (e[k]) r = gf_mul(r, b);
            b = gf_mul(b, b);
        end
        gf_inv = r;
    end
endfunction
