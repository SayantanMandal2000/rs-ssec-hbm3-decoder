// ============================================================================
// rs_ssec_decoder.v   (BASELINE - main paper, midsem slides 5-7)
// Proposed SSEC RS decoder - Fig. 4 of Kwon et al., IEEE TVLSI 2026
//
//   r(x) -> Syndrome Calculation -> (S1,S2) -> Error Vector Generation
//        -> e(x) -> c(x) = r(x) + e(x)
//
// RS(N,K) with 16-bit symbols over GF(2^16); default RS(19,17).
// Non-pipelined (combinational), as evaluated in the paper.
// Syndromes use Horner's method (Sec. IV-A).
// Symbol i = r[16*i +: 16]; data symbols 0..K-1, parity symbols K..N-1,
// so error locations are restricted to alpha^0..alpha^(K-1) (17-way search).
//
// USE_CSE = 1 applies Modification 1 (shared constant-GF network) to this
// baseline, so its area/timing can be compared with the paper mapping in
// synthesis (midsem slide 10: "Synthesize and compare area + critical path").
//
// L is a debug/status output (not in Fig. 4): one-hot location of the
// corrected data symbol, all-zero if no data symbol was corrected.
// ============================================================================
`timescale 1ns/1ps
module rs_ssec_decoder #(
    parameter N       = 19,
    parameter K       = 17,
    parameter HORNER  = 1,
    parameter USE_CSE = 0
) (
    input  wire [16*N-1:0] r,      // received codeword (304 bits)
    output wire [16*K-1:0] c,      // corrected data    (272 bits)
    output wire [K-1:0]    L       // error-location vector (one-hot / zero)
);
    wire [15:0]     s1, s2;
    wire [16*K-1:0] e;

    rs_syndrome #(.N(N), .HORNER(HORNER)) u_syn (
        .r  (r),
        .s1 (s1),
        .s2 (s2)
    );

    rs_ssec_err_vec_gen #(.K(K), .NPOS(K), .USE_CSE(USE_CSE)) u_evg (
        .s1 (s1),
        .s2 (s2),
        .L  (L),
        .e  (e)
    );

    assign c = r[16*K-1:0] ^ e;
endmodule
