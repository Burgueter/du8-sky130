# Makefile — DU8-SKY130 (Simulación RTL, Ensamblador, Síntesis Yosys y GLS SKY130A)
SHELL := /bin/bash
PDK_ROOT ?= $(HOME)/.volare
SKY130_VERILOG := $(PDK_ROOT)/sky130A/libs.ref/sky130_fd_sc_hd/verilog

RTL_CORE := rtl/alu.v rtl/register_bank.v rtl/program_counter.v \
            rtl/instruction_decoder.v rtl/control_unit.v rtl/du8_cpu.v
RTL_ALL  := $(RTL_CORE) rtl/ram.v rtl/rom.v rtl/gpio.v rtl/timer.v \
            rtl/pwm.v rtl/data_bus_decoder.v rtl/rst_sync.v rtl/du8_top.v

.PHONY: all asm test_all synth gls clean

all: asm test_all synth gls

asm:
	@for p in prog01_add prog02_counter_sum prog03_gpio_io prog04_timer_pwm prog05_unmapped_edge prog06_asic_demo; do \
		python3 firmware/assembler/du8_asm.py firmware/programs/$$p.asm -o firmware/programs/$$p.hex; \
	done
	python3 firmware/assembler/du8_asm.py firmware/programs/prog06_asic_demo.asm -o firmware/programs/prog06_asic_demo.hex --vh rtl/rom_contents.vh

test_all:
	source env.sh && iverilog -g2005 -Wall -I rtl -o tb_alu.vvp rtl/alu.v testbench/tb_alu.v && vvp tb_alu.vvp
	source env.sh && iverilog -g2005 -Wall -I rtl -o tb_register_bank.vvp rtl/register_bank.v testbench/tb_register_bank.v && vvp tb_register_bank.vvp
	source env.sh && iverilog -g2005 -Wall -I rtl -o tb_program_counter.vvp rtl/program_counter.v testbench/tb_program_counter.v && vvp tb_program_counter.vvp
	source env.sh && iverilog -g2005 -Wall -I rtl -o tb_ram.vvp rtl/ram.v testbench/tb_ram.v && vvp tb_ram.vvp
	source env.sh && iverilog -g2005 -Wall -DSIMULATION -I rtl -o tb_rom.vvp rtl/rom.v testbench/tb_rom.v && vvp tb_rom.vvp
	source env.sh && iverilog -g2005 -Wall -I rtl -o tb_rst_sync.vvp rtl/rst_sync.v testbench/tb_rst_sync.v && vvp tb_rst_sync.vvp
	source env.sh && iverilog -g2005 -Wall -I rtl -o tb_instruction_decoder.vvp rtl/instruction_decoder.v testbench/tb_instruction_decoder.v && vvp tb_instruction_decoder.vvp
	source env.sh && iverilog -g2005 -Wall -I rtl -o tb_control_unit.vvp rtl/control_unit.v testbench/tb_control_unit.v && vvp tb_control_unit.vvp
	source env.sh && iverilog -g2005 -Wall -DSIMULATION -I rtl -o tb_cpu.vvp $(RTL_CORE) rtl/ram.v rtl/rom.v testbench/tb_cpu.v && vvp tb_cpu.vvp
	source env.sh && iverilog -g2005 -Wall -I rtl -o tb_gpio.vvp rtl/gpio.v testbench/tb_gpio.v && vvp tb_gpio.vvp
	source env.sh && iverilog -g2005 -Wall -I rtl -o tb_timer.vvp rtl/timer.v testbench/tb_timer.v && vvp tb_timer.vvp
	source env.sh && iverilog -g2005 -Wall -I rtl -o tb_pwm.vvp rtl/pwm.v testbench/tb_pwm.v && vvp tb_pwm.vvp
	source env.sh && iverilog -g2005 -Wall -I rtl -o tb_data_bus_decoder.vvp rtl/data_bus_decoder.v testbench/tb_data_bus_decoder.v && vvp tb_data_bus_decoder.vvp
	source env.sh && iverilog -g2005 -Wall -DSIMULATION -I rtl -o tb_du8.vvp $(RTL_ALL) testbench/tb_du8.v && vvp tb_du8.vvp
	source env.sh && iverilog -g2005 -Wall -I rtl -o tb_du8_asic.vvp $(RTL_ALL) testbench/tb_du8_asic.v && vvp tb_du8_asic.vvp

synth:
	source env.sh && yosys -l physical_design/reports/yosys_synth.log -s physical_design/yosys_synth.ys > physical_design/reports/yosys_stdout.txt

gls:
	source env.sh && iverilog -DFUNCTIONAL -DUNIT_DELAY=#1 -o tb_du8_gls.vvp $(SKY130_VERILOG)/primitives.v $(SKY130_VERILOG)/sky130_fd_sc_hd.v physical_design/reports/du8_top_synth.v testbench/tb_du8_gls.v && vvp tb_du8_gls.vvp

clean:
	rm -f *.vvp *.vcd
