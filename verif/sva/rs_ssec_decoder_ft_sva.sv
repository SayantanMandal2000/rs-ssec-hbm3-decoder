// ============================================================================
// rs_ssec_decoder_ft_sva.sv - port-level SystemVerilog assertions and covers
// for rs_ssec_decoder_ft. Attached with verif/sva/rs_ssec_sva_bind.sv; nothing
// here changes the design.
//
// Timing reference (sampled values): the word is accepted at edge t
// (in_valid && in_ready); out_valid is seen at t+4, or t+8 after one retry.
//
// Properties
//   P1  out_valid is a one-cycle pulse; the decoder is ready when it fires
//   P2  in_ready drops after an accept (one word in flight)
//   P3  latency is exactly 4 or 8 cycles (always 4 without the check)
//   P4  {verified, uncorrectable, recovery_fail}: exactly one per result
//   P5  verified  ->  exactly one of no_error / corrected
//   P6  recovered -> verified and fault_detected; recovery_fail -> fault_detected
//   P7  out_L is one-hot or zero and agrees with out_pos (31 = none)
//   P8  verified output is a codeword; uncorrectable output is not   (check on)
//   P9  without the check no fault/recovery flag can be raised          (check off)
//   P10 counters advance exactly with out_valid / fault_detected / recovered
//   P11 no X/Z on outputs when out_valid
// ============================================================================
module rs_ssec_decoder_ft_sva #(
    parameter N = 19, parameter K = 17, parameter NPOS = 17, parameter ENABLE_CHECK = 1
) (
    input logic            clk, rst_n,
    input logic            in_valid, in_ready,
    input logic            out_valid,
    input logic [16*K-1:0] out_data,
    input logic [16*N-1:0] out_cw,
    input logic [NPOS-1:0] out_L,
    input logic [4:0]      out_pos,
    input logic            no_error, corrected, uncorrectable, fault_detected,
    input logic            recovered, recovery_fail, verified,
    input logic [31:0]     cnt_words, cnt_faults, cnt_recovered
);
    // syndrome of the delivered codeword (independent copy of the RTL block)
    logic [15:0] o_s1, o_s2;
    rs_syndrome #(.N(N)) u_out_syn (.r(out_cw), .s1(o_s1), .s2(o_s2));
    wire out_is_codeword = (o_s1 == 16'h0) && (o_s2 == 16'h0);
    wire accept = in_valid && in_ready;

    default clocking cb @(posedge clk); endclocking
    default disable iff (!rst_n);

    // P1
    a_valid_pulse:    assert property (out_valid |=> !out_valid);
    a_ready_on_valid: assert property (out_valid |-> in_ready);
    // P2
    a_one_in_flight:  assert property (accept |=> !in_ready);
    // P3
    a_latency:        assert property (accept |-> (##4 out_valid) or (##8 out_valid));
    a_no_early_valid: assert property (accept |=> !out_valid [*3]);
    // P4 - P6
    a_partition:      assert property (out_valid |-> $onehot({verified, uncorrectable, recovery_fail}));
    a_verified_kind:  assert property (out_valid && verified |-> no_error ^ corrected);
    a_unverified:     assert property (out_valid && !verified |-> !no_error && !corrected);
    a_recovered:      assert property (out_valid && recovered |-> verified && fault_detected);
    a_fail_flagged:   assert property (out_valid && recovery_fail |-> fault_detected);
    // P7
    a_L_onehot0:      assert property (out_valid |-> $onehot0(out_L));
    a_pos_none:       assert property (out_valid && (out_L == '0) |-> out_pos == 5'd31);
    a_pos_match:      assert property (out_valid && (out_L != '0) |-> out_L[out_pos]);
    // P10
    a_cnt_words:      assert property (##1 (cnt_words == $past(cnt_words) + (out_valid ? 32'd1 : 32'd0)));
    a_cnt_faults:     assert property (##1 (cnt_faults == $past(cnt_faults) + ((out_valid && fault_detected) ? 32'd1 : 32'd0)));
    a_cnt_recovered:  assert property (##1 (cnt_recovered == $past(cnt_recovered) + ((out_valid && recovered) ? 32'd1 : 32'd0)));
    // P11
    a_known:          assert property (out_valid |-> !$isunknown({out_data, out_cw, out_L, out_pos,
                                                                  no_error, corrected, uncorrectable, fault_detected,
                                                                  recovered, recovery_fail, verified}));

    generate
        if (ENABLE_CHECK != 0) begin : g_check
            // P8
            a_verified_codeword: assert property (out_valid && verified |-> out_is_codeword);
            a_ue_not_codeword:   assert property (out_valid && uncorrectable |-> !out_is_codeword);
            // coverage of every outcome and both latencies
            c_clean:      cover property (out_valid && verified && no_error);
            c_corrected:  cover property (out_valid && verified && corrected);
            c_recovered:  cover property (out_valid && recovered);
            c_uncorrect:  cover property (out_valid && uncorrectable);
            c_rec_fail:   cover property (out_valid && recovery_fail);
            c_retry:      cover property (accept ##8 out_valid);
        end else begin : g_nocheck
            // P9
            a_no_ft_flags: assert property (out_valid |-> !fault_detected && !recovered && !recovery_fail);
            a_latency4:    assert property (accept |-> ##4 out_valid);
        end
    endgenerate

    genvar gi;
    generate
        for (gi = 0; gi < NPOS; gi = gi + 1) begin : g_cov_pos
            c_pos: cover property (out_valid && verified && corrected && out_pos == gi);
        end
    endgenerate
endmodule
