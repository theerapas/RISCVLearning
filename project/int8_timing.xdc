create_clock -name clk -period 20.000 [get_ports clk]

# Model the same external I/O timing for both builds.
set data_inputs [filter [all_inputs] {NAME != clk}]
set_input_delay -clock [get_clocks clk] -max 2.000 $data_inputs
set_input_delay -clock [get_clocks clk] -min 0.000 $data_inputs
set_output_delay -clock [get_clocks clk] -max 2.000 [all_outputs]
set_output_delay -clock [get_clocks clk] -min 0.000 [all_outputs]
