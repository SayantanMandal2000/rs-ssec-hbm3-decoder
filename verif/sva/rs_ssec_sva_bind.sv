// Attach the assertion module to every rs_ssec_decoder_ft instance.
// Elaborate this module as an extra top, e.g.  xelab tb_rs_ssec_decoder_ft rs_ssec_sva_bind
module rs_ssec_sva_bind;
    bind rs_ssec_decoder_ft rs_ssec_decoder_ft_sva #(
        .N(N), .K(K), .NPOS(NPOS), .ENABLE_CHECK(ENABLE_CHECK)
    ) u_sva (
        .clk(clk), .rst_n(rst_n), .in_valid(in_valid), .in_ready(in_ready),
        .out_valid(out_valid), .out_data(out_data), .out_cw(out_cw), .out_L(out_L), .out_pos(out_pos),
        .no_error(no_error), .corrected(corrected), .uncorrectable(uncorrectable),
        .fault_detected(fault_detected), .recovered(recovered), .recovery_fail(recovery_fail),
        .verified(verified), .cnt_words(cnt_words), .cnt_faults(cnt_faults), .cnt_recovered(cnt_recovered)
    );
endmodule
