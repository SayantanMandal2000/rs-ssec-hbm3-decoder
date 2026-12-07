# ============================================================================
# synth_compare.tcl - midsem slide 14 "Evaluation plan": area and timing of
# the main-paper baseline vs. each modification, Vivado out-of-context synthesis.
#
# Usage (from the repository root):
#   vivado -mode batch -source syn/vivado/synth_compare.tcl -tclargs xc7a100tcsg324-1
# or in the Tcl console:
#   set argv {xc7a100tcsg324-1}; source syn/vivado/synth_compare.tcl
#
# Runs:
#   A_paper      rs_ssec_decoder      USE_CSE=0                   combinational (main paper)
#   A_mod1       rs_ssec_decoder      USE_CSE=1                   combinational (+ Mod 1)
#   FT_original  rs_ssec_decoder_ft   USE_CSE=0 ENABLE_CHECK=0    clocked, no check
#   FT_proposed  rs_ssec_decoder_ft   USE_CSE=1 ENABLE_CHECK=1    clocked, Mods 1-3
# Timing: 10 ns clock; combinational runs use a virtual clock on all I/O so the
# reported data-path delay is the r -> c path. Post-synthesis estimates only.
# Results: syn/vivado/reports/<run>_util.rpt, reports/<run>_timing.rpt, reports/summary.csv
# ============================================================================
set part [expr {[llength $argv] > 0 ? [lindex $argv 0] : "xc7a100tcsg324-1"}]
set here [file normalize [file dirname [info script]]]
set src  [file normalize [file join $here .. .. rtl]]
set out  [file join $here reports]
set rtl {gf16_cmul.v gf16_cmul_bank_cse_p17.v gf16_cmul_bank_cse_p19.v rs_syndrome.v
         rs_ssec_err_vec_gen.v rs_ssec_decoder.v rs_ssec_decoder_ft.v}
set runs {
    {A_paper     rs_ssec_decoder    {USE_CSE=0}                comb}
    {A_mod1      rs_ssec_decoder    {USE_CSE=1}                comb}
    {FT_original rs_ssec_decoder_ft {USE_CSE=0 ENABLE_CHECK=0} seq}
    {FT_proposed rs_ssec_decoder_ft {USE_CSE=1 ENABLE_CHECK=1} seq}
}
file mkdir [file join $out]
foreach f $rtl { read_verilog [file join $src $f] }
set csv [open [file join $out summary.csv] w]
puts $csv "run,top,generics,LUTs,FFs,worst_data_path_ns,WNS_ns"

foreach r $runs {
    lassign $r name top gens kind
    set gargs {}
    foreach g $gens { lappend gargs -generic $g }
    synth_design -top $top -part $part -mode out_of_context -include_dirs $src {*}$gargs
    if {$kind eq "comb"} {
        create_clock -name vclk -period 10.000
        set_input_delay  -clock vclk 0 [all_inputs]
        set_output_delay -clock vclk 0 [all_outputs]
    } else {
        create_clock -name clk -period 10.000 [get_ports clk]
    }
    report_utilization     -file [file join $out ${name}_util.rpt]
    report_timing_summary  -file [file join $out ${name}_timing.rpt] -max_paths 5
    set luts [llength [get_cells -hier -filter {PRIMITIVE_GROUP == LUT}]]
    set ffs  [llength [get_cells -hier -filter {PRIMITIVE_GROUP == FLOP_LATCH}]]
    set p    [lindex [get_timing_paths -max_paths 1 -nworst 1 -setup] 0]
    set dly  [get_property DATAPATH_DELAY $p]
    set wns  [get_property SLACK $p]
    puts $csv "$name,$top,[join $gens { }],$luts,$ffs,$dly,$wns"
    puts "### $name : LUTs $luts  FFs $ffs  worst data path $dly ns  WNS $wns ns"
    close_design
}
close $csv
puts "### summary written to [file join $out summary.csv]"
