# OpenSTA script: worst setup path of one mapped netlist.
# env: LIBERTY, NETLIST, TOP, PERIOD_NS, SEQ (1 = clocked design, 0 = combinational)
read_liberty $::env(LIBERTY)
read_verilog $::env(NETLIST)
link_design  $::env(TOP)
set period $::env(PERIOD_NS)
if {$::env(SEQ)} {
    create_clock -name clk -period $period [get_ports clk]
    set_input_delay  0 -clock clk [all_inputs]
    set_output_delay 0 -clock clk [all_outputs]
} else {
    # combinational block: measure port-to-port delay against a virtual clock
    create_clock -name vclk -period $period
    set_input_delay  0 -clock vclk [all_inputs]
    set_output_delay 0 -clock vclk [all_outputs]
}
set_load 0.005 [all_outputs]
report_checks -path_delay max -format full -digits 3
report_wns
report_tns
exit
