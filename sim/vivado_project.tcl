# Create a Vivado project with all sources and the four simulation sets.
#   vivado -mode batch -source sim/vivado_project.tcl -tclargs [part]
#   (or in the Tcl console: set argv {}; source sim/vivado_project.tcl)
# Then open build/vivado/rs_ssec.xpr, pick a top under Simulation Sources, Run Simulation, `run all`.
set part [expr {[llength $argv] > 0 ? [lindex $argv 0] : "xc7a100tcsg324-1"}]
set root [file normalize [file join [file dirname [info script]] ..]]
create_project rs_ssec [file join $root build vivado] -part $part -force
add_files -norecurse [glob [file join $root rtl *.v]] [file join $root rtl gf16_func.vh]
set_property file_type {Verilog Header} [get_files gf16_func.vh]
set_property include_dirs [file join $root rtl] [get_filesets sources_1]
set_property top rs_ssec_decoder_ft [get_filesets sources_1]
add_files -fileset sim_1 -norecurse [glob [file join $root verif tb *.v]] [file join $root verif tb data hbm3_codewords.mem]
set_property include_dirs [file join $root rtl] [get_filesets sim_1]
set_property top tb_rs_ssec_decoder_ft [get_filesets sim_1]
set_property -name {xsim.simulate.runtime} -value {all} -objects [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
puts "### project ready: [file join $root build vivado rs_ssec.xpr]"
