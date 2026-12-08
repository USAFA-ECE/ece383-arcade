# Canonical arcade JA4 and Digilent Nexys Video Rev A master XDC.
set_property -dict {PACKAGE_PIN R4 IOSTANDARD LVCMOS33} [get_ports clk]
set_property -dict {PACKAGE_PIN G4 IOSTANDARD LVCMOS15} [get_ports cpu_resetn]
set_property -dict {PACKAGE_PIN AB18 IOSTANDARD LVCMOS33 DRIVE 8 SLEW SLOW} [get_ports trackball_led_data]
create_clock -period 10.000 -name sys_clk [get_ports clk]
set_false_path -from [get_ports cpu_resetn] -to [get_cells {reset_sync_reg[0]}]
# SK6812 has no capture clock or synchronous setup/hold relationship to clk.
# Bound Q-to-pad delay to 10 ns (nominal pulse highs are 300/600 ns, tolerance
# +/-150 ns), excluding global clock insertion delay from this interface check.
set_max_delay -datapath_only 10.000 -to [get_ports trackball_led_data]
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property BITSTREAM.CONFIG.UNUSEDPIN Pullnone [current_design]
