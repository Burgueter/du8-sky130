# ============================================================================
# Archivo      : physical_design/constraints/du8_top.sdc
# Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
# Descripción  : Restricciones de temporización SDC para OpenLane 2 / OpenROAD.
#                Frecuencia objetivo inicial: 1 MHz (periodo = 1000.0 ns).
# ============================================================================

create_clock -name clk -period 1000.0 [get_ports {clk}]

set_clock_uncertainty 0.25 [get_clocks {clk}]
set_clock_transition  0.15 [get_clocks {clk}]

# Entradas asíncronas sincronizadas internamente (2-FF en rst_sync y gpio)
set_false_path -from [get_ports {rst_n}]
set_input_delay  -clock [get_clocks {clk}] 20.0 [get_ports {gpio_in[*]}]
set_output_delay -clock [get_clocks {clk}] 20.0 [get_ports {gpio_out[*]}]
set_output_delay -clock [get_clocks {clk}] 20.0 [get_ports {gpio_oe[*]}]
set_output_delay -clock [get_clocks {clk}] 20.0 [get_ports {halted}]

set_driving_cell -lib_cell sky130_fd_sc_hd__inv_2 -pin Y [all_inputs]
set_load 0.0334 [all_outputs]
