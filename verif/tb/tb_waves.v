// Waveform wrapper used by sim/run.sh --waves. Instantiates the testbench named
// by `TBTOP and dumps every signal below it.
//   +dumpfile=<path>   output file (.fst with Verilator --trace-fst or Icarus -fst, else .vcd)
`timescale 1ns/1ps
module tb_waves;
    `TBTOP u_tb ();
    reg [8*512-1:0] dumpfile;
    initial begin
        if (!$value$plusargs("dumpfile=%s", dumpfile)) dumpfile = "waves.fst";
        $dumpfile(dumpfile);
        $dumpvars(0, u_tb);
    end
endmodule
