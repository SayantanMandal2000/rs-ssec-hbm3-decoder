// ============================================================================
// rs_ssec_ft_formal.sv - formal harness for rs_ssec_decoder_ft (SymbiYosys).
//
// Every input is free on every cycle, including the fault-injection port, so
// each property must hold for ANY input word and ANY injected fault.
// Properties use immediate assertions + $past, which open-source Yosys supports
// fully; they restate verif/sva (P1-P10) in that form.
//
//   F1  out_valid is a 1-cycle pulse and only follows an accepted word
//   F2  in_ready is high with out_valid and low right after an accept
//   F3  latency is exactly 4 or 8 cycles (always 4 without the check)
//   F4  exactly one of {verified, uncorrectable, recovery_fail} per result
//   F5  verified -> no_error XOR corrected;  else neither
//   F6  recovered -> verified & fault_detected;  recovery_fail -> fault_detected
//   F7  out_L one-hot or zero; out_pos consistent with out_L
//   F8  no fault/recovery flag without the check
//   F9  counters advance exactly with out_valid / fault_detected / recovered
//   F10 (CHECK_DATA) verified -> out_cw is a codeword; uncorrectable -> it is not
// ============================================================================
`default_nettype none
module rs_ssec_ft_formal #(
    parameter N = 19, parameter K = 17, parameter NPOS = 17,
    parameter USE_CSE = 1, parameter ENABLE_CHECK = 1
) (
    input wire            clk,
    input wire            rst_n,
    input wire            in_valid,
    input wire [16*N-1:0] in_cw,
    input wire            inj_en,
    input wire            inj_persistent,
    input wire [31:0]     inj_mask
);
    wire            in_ready, out_valid;
    wire [16*K-1:0] out_data;
    wire [16*N-1:0] out_cw;
    wire [NPOS-1:0] out_L;
    wire [4:0]      out_pos;
    wire            no_error, corrected, uncorrectable, fault_detected, recovered, recovery_fail, verified;
    wire [31:0]     cnt_words, cnt_faults, cnt_recovered;

    rs_ssec_decoder_ft #(.N(N), .K(K), .NPOS(NPOS), .USE_CSE(USE_CSE), .ENABLE_CHECK(ENABLE_CHECK)) dut (
        .clk(clk), .rst_n(rst_n), .in_valid(in_valid), .in_ready(in_ready), .in_cw(in_cw),
        .inj_en(inj_en), .inj_persistent(inj_persistent), .inj_mask(inj_mask),
        .out_valid(out_valid), .out_data(out_data), .out_cw(out_cw), .out_L(out_L), .out_pos(out_pos),
        .no_error(no_error), .corrected(corrected), .uncorrectable(uncorrectable),
        .fault_detected(fault_detected), .recovered(recovered), .recovery_fail(recovery_fail),
        .verified(verified), .cnt_words(cnt_words), .cnt_faults(cnt_faults), .cnt_recovered(cnt_recovered));

    // ---------------------------------------------------------------- reset at time 0
    reg f_init = 1'b1;
    reg f_past_valid = 1'b0;
    reg f_rst_n_q = 1'b0;                 // rst_n one cycle ago ($past is only legal in clocked blocks)
    always @(posedge clk) begin
        f_init       <= 1'b0;
        f_past_valid <= 1'b1;
        f_rst_n_q    <= rst_n;
    end
    always @(*) if (f_init) assume (!rst_n);

    wire f_live = f_past_valid && rst_n && f_rst_n_q;      // out of reset for >= 1 cycle
    wire accept = in_valid && in_ready;

    // ---------------------------------------------------------------- latency tracker
    reg       f_busy;
    reg [3:0] f_lat;
    always @(posedge clk) begin
        if (!rst_n) begin
            f_busy <= 1'b0;
            f_lat  <= 4'd0;
        end else if (accept) begin
            f_busy <= 1'b1;
            f_lat  <= 4'd1;
        end else if (f_busy) begin
            f_lat  <= f_lat + 4'd1;
            if (out_valid) f_busy <= 1'b0;
        end
    end

    // ---------------------------------------------------------------- properties
    always @(posedge clk) begin
        if (f_live) begin
            // F1, F2
            if ($past(out_valid))         assert (!out_valid);
            if ($past(accept))            assert (!in_ready);
            if (out_valid)                assert (in_ready);
            if (out_valid)                assert (f_busy);
            if (f_busy)                   assert (f_lat <= 4'd8);
            if (out_valid) begin
                // F3
                if (ENABLE_CHECK != 0) assert (f_lat == 4'd4 || f_lat == 4'd8);
                else                   assert (f_lat == 4'd4);
                // F4
                assert ((verified ^ uncorrectable ^ recovery_fail) &&
                        !(verified & uncorrectable) && !(verified & recovery_fail) && !(uncorrectable & recovery_fail));
                // F5
                if (verified) assert (no_error ^ corrected);
                else          assert (!no_error && !corrected);
                // F6
                if (recovered)     assert (verified && fault_detected);
                if (recovery_fail) assert (fault_detected);
                // F7
                assert ((out_L & (out_L - 1'b1)) == {NPOS{1'b0}});
                if (out_L == {NPOS{1'b0}}) assert (out_pos == 5'd31);
                else begin
                    assert (out_pos < NPOS);
                    assert (out_L[out_pos]);
                end
                // F8
                if (ENABLE_CHECK == 0) assert (!fault_detected && !recovered && !recovery_fail);
            end
        end
        // F9: counters update on the same edge that raises out_valid
        if (f_live) begin
            assert (cnt_words     == $past(cnt_words)     + {31'd0, out_valid});
            assert (cnt_faults    == $past(cnt_faults)    + {31'd0, out_valid & fault_detected});
            assert (cnt_recovered == $past(cnt_recovered) + {31'd0, out_valid & recovered});
        end
    end

`ifdef CHECK_DATA
    // ---------------------------------------------------------------- F10
    wire [15:0] f_s1, f_s2;
    rs_syndrome #(.N(N)) u_out_syn (.r(out_cw), .s1(f_s1), .s2(f_s2));
    always @(posedge clk) begin
        if (f_live && out_valid && ENABLE_CHECK != 0) begin
            if (verified)      assert (f_s1 == 16'd0 && f_s2 == 16'd0);
            if (uncorrectable) assert (f_s1 != 16'd0 || f_s2 != 16'd0);
        end
    end
`endif

    // ---------------------------------------------------------------- covers (reachability)
    always @(posedge clk) begin
        if (f_live) begin
            cover (out_valid && verified && no_error);
            cover (out_valid && verified && corrected);
            cover (out_valid && uncorrectable);
            if (ENABLE_CHECK != 0) begin
                cover (out_valid && recovered);
                cover (out_valid && recovery_fail);
                cover (out_valid && f_lat == 4'd8);
            end
        end
    end
endmodule
`default_nettype wire
