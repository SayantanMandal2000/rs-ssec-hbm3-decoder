// ============================================================================
// tb_hbm3_codeword_check.v  --  field-polynomial / code-convention check
//
// Feeds known RS(19,17) codewords (e.g. from the JESD238 spec, a vendor model
// or data + ECC read from an HBM3 device) into the decoder and checks that
// both syndromes are zero:
//
//     S1 = 0 and S2 = 0  -> valid codeword: the field polynomial (GF16_POLY),
//                           the code roots (alpha, alpha^2) and the symbol /
//                           bit order of the RTL all match the source.
//     otherwise          -> at least one of those differs (or the codeword
//                           itself contains an error).
//
// Input file (default "hbm3_codewords.mem", override with +CW=<file>):
//   one 304-bit codeword per line, 76 hex digits, no 0x / 'h prefix.
//   Symbol 0 (first data symbol) = the LAST 4 hex digits (bits [15:0]);
//   symbols 17..18 (parity)      = the FIRST 8 hex digits (bits [303:272]).
//   // comments are allowed.
//
// In Vivado: add the .mem file to Simulation Sources (Vivado copies .mem files
// into the simulation run directory), set this module as top, then run all.
// ============================================================================
`timescale 1ns/1ps
module tb_hbm3_codeword_check;
    localparam N    = 19;
    localparam K    = 17;
    localparam MAXV = 1024;

    reg  [16*N-1:0] mem [0:MAXV-1];
    reg  [16*N-1:0] r;
    wire [16*K-1:0] c;
    wire [K-1:0]    L;

    rs_ssec_decoder #(.N(N), .K(K)) dut (.r(r), .c(c), .L(L));

    integer         i, nv, nvalid;
    reg [8*256-1:0] fname;

    initial begin
        for (i = 0; i < MAXV; i = i + 1)
            mem[i] = {16*N{1'bx}};

        if (!$value$plusargs("CW=%s", fname))
            fname = "hbm3_codewords.mem";
        $readmemh(fname, mem);

        r      = {16*N{1'b0}};
        nv     = 0;
        nvalid = 0;
        #1;

        i = 0;
        while (i < MAXV && (^mem[i] !== 1'bx)) begin
            r = mem[i];
            #10;
            nv = nv + 1;
            if (dut.s1 === 16'h0000 && dut.s2 === 16'h0000) begin
                nvalid = nvalid + 1;
                $display("CW %0d : S1 = %h  S2 = %h  -> VALID codeword", i, dut.s1, dut.s2);
            end else begin
                $display("CW %0d : S1 = %h  S2 = %h  -> NOT valid (L = %b)", i, dut.s1, dut.s2, L);
            end
            i = i + 1;
        end

        if (nv == 0)
            $display("No codewords read from %0s : check the file name and that it is in Simulation Sources", fname);
        else if (nvalid == nv)
            $display("ALL %0d CODEWORDS VALID : field polynomial, code roots and symbol order match", nv);
        else
            $display("%0d of %0d CODEWORDS NOT VALID : polynomial, roots or symbol/bit order differ (or the codeword has an error)",
                     nv - nvalid, nv);
        $finish;
    end
endmodule
