// ============================================================================
// rs_ssec_decoder_ft.v   (PROPOSED - midsem slides 9, 17, 18)
//
//   RS decoder -> GF optimization -> error correction -> fault checking
//              -> re-decode if fault occurs -> verified output
//
// Core   : same inverse-free SSEC relation as the main paper (17-way search,
//          NPOS = K by default), so the correction function is unchanged.
// Mod 1  : USE_CSE = 1 - all constant products from one shared XOR network.
// Mod 2  : after correction, the syndromes of the corrected codeword are
//          recalculated. The result must agree with the decoder's own claim;
//          otherwise fault_detected is raised.
//              claim no-error / corrected : S' must be 0
//              claim uncorrectable        : S' must be non-zero
//          (Recomputing S' of {corrected data, received parity} is the same
//          test as the partial re-encoding / parity comparison of slide 12.)
// Mod 3  : on a fault (or an uncorrectable claim) on the first attempt, the
//          temporary decoder state is cleared and the buffered word is decoded
//          again. Data are marked verified only if the check passes; if the
//          second attempt is still inconsistent, recovery_fail is reported,
//          and a consistent uncorrectable result is reported as uncorrectable.
//
// Latency : 4 clocks from the accepting edge (IDLE->SYN->COR->CHK->output),
//           8 clocks when a re-decode is taken. One word in flight (in_ready).
//
// ENABLE_CHECK = 0 removes Mods 2 and 3 (same pipeline, no check, no retry):
//           used as the reference "original" decoder in the testbench.
//
// Fault injection (verification only; tie inj_en = 0 in a product):
//   inj_mask is XOR-ed into the syndrome register {S1,S2} when it is written,
//   on the first attempt only (transient) or on every attempt (inj_persistent).
// ============================================================================
`timescale 1ns/1ps
module rs_ssec_decoder_ft #(
    parameter N            = 19,
    parameter K            = 17,
    parameter NPOS         = K,     // 17 = paper's 17-way search; 19 adds parity positions
    parameter USE_CSE      = 1,     // Modification 1
    parameter ENABLE_CHECK = 1      // Modifications 2 and 3
) (
    input  wire            clk,
    input  wire            rst_n,
    // input word
    input  wire            in_valid,
    output wire            in_ready,
    input  wire [16*N-1:0] in_cw,
    // fault injection (verification)
    input  wire            inj_en,
    input  wire            inj_persistent,
    input  wire [31:0]     inj_mask,
    // result (held until the next result; out_valid is a 1-cycle pulse)
    output reg             out_valid,
    output reg  [16*K-1:0] out_data,        // corrected data; use only if verified
    output reg  [16*N-1:0] out_cw,          // corrected codeword
    output reg  [NPOS-1:0] out_L,           // one-hot error location (0 = none)
    output reg  [4:0]      out_pos,         // error position, 31 = none
    output reg             no_error,
    output reg             corrected,
    output reg             uncorrectable,
    output reg             fault_detected,
    output reg             recovered,
    output reg             recovery_fail,
    output reg             verified,
    // statistics
    output reg  [31:0]     cnt_words,
    output reg  [31:0]     cnt_faults,
    output reg  [31:0]     cnt_recovered
);
    localparam [2:0] S_IDLE = 3'd0, S_SYN = 3'd1, S_COR = 3'd2, S_CHK = 3'd3, S_CLR = 3'd4;

    reg [2:0]      state;
    reg            attempt;          // 0 = first decode, 1 = re-decode
    reg            fault_seen;       // inconsistency seen on the first attempt
    reg [16*N-1:0] buf_cw;           // received word, kept for re-decoding
    reg [15:0]     s1_r, s2_r;       // syndrome register (fault-injection point)
    reg [16*N-1:0] cor_r;            // corrected codeword
    reg [NPOS-1:0] L_r;
    reg            ne_r, ue_r;       // claim: no error / uncorrectable

    assign in_ready = (state == S_IDLE);

    // ---------------------------------------------------------------- SYN
    wire [15:0] s1_w, s2_w;
    rs_syndrome #(.N(N)) u_syn (.r(buf_cw), .s1(s1_w), .s2(s2_w));
    wire        inject = inj_en & (~attempt | inj_persistent);

    // ---------------------------------------------------------------- COR (paper core, Mod 1 inside)
    wire [NPOS-1:0]    L_w;
    wire [16*NPOS-1:0] e_w;
    rs_ssec_err_vec_gen #(.K(K), .NPOS(NPOS), .USE_CSE(USE_CSE)) u_evg (
        .s1 (s1_r), .s2 (s2_r), .L (L_w), .e (e_w));

    wire [16*N-1:0] e_full;
    assign e_full[16*NPOS-1:0] = e_w;
    generate
        if (NPOS < N) begin : g_pad
            assign e_full[16*N-1:16*NPOS] = {(16*(N-NPOS)){1'b0}};
        end
    endgenerate

    wire syn_nz = |{s1_r, s2_r};

    // ---------------------------------------------------------------- CHK (Mod 2)
    wire [15:0] cs1, cs2;
    rs_syndrome #(.N(N)) u_chk (.r(cor_r), .s1(cs1), .s2(cs2));
    wire sp_zero    = ~|{cs1, cs2};
    wire consistent = (ENABLE_CHECK == 0) ? 1'b1 : (ue_r ? ~sp_zero : sp_zero);
    wire need_retry = (ENABLE_CHECK != 0) && !attempt && (!consistent || ue_r);
    wire final_ok   = consistent & ~ue_r;
    // a fault was seen on either attempt, or a re-decode changed the outcome
    wire fault_now  = fault_seen | ~consistent | (final_ok & attempt);

    // one-hot L -> position
    reg [4:0] pos_w;
    integer   k;
    always @* begin
        pos_w = 5'd31;
        for (k = 0; k < NPOS; k = k + 1)
            if (L_r[k]) pos_w = k[4:0];
    end

    // ---------------------------------------------------------------- FSM
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state          <= S_IDLE;
            attempt        <= 1'b0;
            fault_seen     <= 1'b0;
            buf_cw         <= {16*N{1'b0}};
            s1_r           <= 16'h0000;
            s2_r           <= 16'h0000;
            cor_r          <= {16*N{1'b0}};
            L_r            <= {NPOS{1'b0}};
            ne_r           <= 1'b0;
            ue_r           <= 1'b0;
            out_valid      <= 1'b0;
            out_data       <= {16*K{1'b0}};
            out_cw         <= {16*N{1'b0}};
            out_L          <= {NPOS{1'b0}};
            out_pos        <= 5'd31;
            no_error       <= 1'b0;
            corrected      <= 1'b0;
            uncorrectable  <= 1'b0;
            fault_detected <= 1'b0;
            recovered      <= 1'b0;
            recovery_fail  <= 1'b0;
            verified       <= 1'b0;
            cnt_words      <= 32'd0;
            cnt_faults     <= 32'd0;
            cnt_recovered  <= 32'd0;
        end else begin
            out_valid <= 1'b0;
            case (state)
                S_IDLE: begin
                    if (in_valid) begin
                        buf_cw     <= in_cw;
                        attempt    <= 1'b0;
                        fault_seen <= 1'b0;
                        state      <= S_SYN;
                    end
                end
                S_SYN: begin       // syndrome register (fault-injection point)
                    s1_r  <= s1_w ^ (inject ? inj_mask[31:16] : 16'h0000);
                    s2_r  <= s2_w ^ (inject ? inj_mask[15:0]  : 16'h0000);
                    state <= S_COR;
                end
                S_COR: begin       // inverse-free correction
                    cor_r <= buf_cw ^ e_full;
                    L_r   <= L_w;
                    ne_r  <= ~syn_nz;
                    ue_r  <= syn_nz & ~|L_w;
                    state <= S_CHK;
                end
                S_CHK: begin       // Mod 2: syndrome check of the corrected word
                    if (need_retry) begin
                        fault_seen <= ~consistent;
                        state      <= S_CLR;
                    end else begin
                        out_valid      <= 1'b1;
                        out_data       <= cor_r[16*K-1:0];
                        out_cw         <= cor_r;
                        out_L          <= L_r;
                        out_pos        <= pos_w;
                        verified       <= final_ok;
                        no_error       <= final_ok & ne_r;
                        corrected      <= final_ok & ~ne_r;
                        uncorrectable  <= consistent & ue_r;
                        recovery_fail  <= ~consistent;
                        recovered      <= final_ok & attempt;
                        fault_detected <= fault_now;
                        cnt_words      <= cnt_words + 32'd1;
                        if (fault_now)          cnt_faults    <= cnt_faults + 32'd1;
                        if (final_ok & attempt) cnt_recovered <= cnt_recovered + 32'd1;
                        state          <= S_IDLE;
                    end
                end
                S_CLR: begin       // Mod 3: clear temporary state, decode again
                    s1_r    <= 16'h0000;
                    s2_r    <= 16'h0000;
                    cor_r   <= {16*N{1'b0}};
                    L_r     <= {NPOS{1'b0}};
                    ne_r    <= 1'b0;
                    ue_r    <= 1'b0;
                    attempt <= 1'b1;
                    state   <= S_SYN;
                end
                default: state <= S_IDLE;
            endcase
        end
    end
endmodule
