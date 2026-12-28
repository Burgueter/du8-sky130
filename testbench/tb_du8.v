// ============================================================================
// Archivo      : testbench/tb_du8.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Descripción  : Testbench de sistema completo (Etapa 7) para rtl/du8_top.v.
//                Valida integración completa CPU + ROM + RAM + GPIO + Timer +
//                PWM + rst_sync ejecutando 5 programas ensamblados:
//                  1. prog01_add         : R0=1Eh, ACC=1Eh (Sec. 14)
//                  2. prog02_counter_sum : Suma 1..10 = 37h (55) + RAM + CMP/JNZ
//                  3. prog03_gpio_io     : Lectura GPIO_IN (2-FF) + GPIO_OUT/OE
//                  4. prog04_timer_pwm   : Timer 16-bit CMPF/W1C + PWM 40% en GPIO0
//                  5. prog05_unmapped    : Direcciones no asignadas y borde RAM
//                  6. Prueba de reset en caliente durante ejecución y recuperación.
// Compilación  : iverilog -g2005 -Wall -DSIMULATION -I rtl -o tb_du8.vvp \
//                rtl/*.v testbench/tb_du8.v
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

module tb_du8;

    reg        clk;
    reg        rst_n_1, rst_n_2, rst_n_3, rst_n_4, rst_n_5;
    reg  [7:0] gpio_in_3;

    wire [7:0] gpio_out_1, gpio_oe_1;
    wire       halted_1;

    wire [7:0] gpio_out_2, gpio_oe_2;
    wire       halted_2;

    wire [7:0] gpio_out_3, gpio_oe_3;
    wire       halted_3;

    wire [7:0] gpio_out_4, gpio_oe_4;
    wire       halted_4;

    wire [7:0] gpio_out_5, gpio_oe_5;
    wire       halted_5;

    integer test_count;
    integer error_count;
    integer cyc;
    integer pwm_highs;
    integer k;

    // Reloj de 1 MHz (periodo = 1000 ns)
    initial clk = 1'b0;
    always #500 clk = ~clk;

    // 5 instancias parametrizadas de du8_top para la suite de sistema
    du8_top #(.ROM_FILE("firmware/programs/prog01_add.hex")) dut1 (
        .clk(clk), .rst_n(rst_n_1), .gpio_in(8'h00),
        .gpio_out(gpio_out_1), .gpio_oe(gpio_oe_1), .halted(halted_1)
    );

    du8_top #(.ROM_FILE("firmware/programs/prog02_counter_sum.hex")) dut2 (
        .clk(clk), .rst_n(rst_n_2), .gpio_in(8'h00),
        .gpio_out(gpio_out_2), .gpio_oe(gpio_oe_2), .halted(halted_2)
    );

    du8_top #(.ROM_FILE("firmware/programs/prog03_gpio_io.hex")) dut3 (
        .clk(clk), .rst_n(rst_n_3), .gpio_in(gpio_in_3),
        .gpio_out(gpio_out_3), .gpio_oe(gpio_oe_3), .halted(halted_3)
    );

    du8_top #(.ROM_FILE("firmware/programs/prog04_timer_pwm.hex")) dut4 (
        .clk(clk), .rst_n(rst_n_4), .gpio_in(8'h00),
        .gpio_out(gpio_out_4), .gpio_oe(gpio_oe_4), .halted(halted_4)
    );

    du8_top #(.ROM_FILE("firmware/programs/prog05_unmapped_edge.hex")) dut5 (
        .clk(clk), .rst_n(rst_n_5), .gpio_in(8'h00),
        .gpio_out(gpio_out_5), .gpio_oe(gpio_oe_5), .halted(halted_5)
    );

    task check_u8;
        input [7:0]      got;
        input [7:0]      exp;
        input [8*36-1:0] desc;
        begin
            test_count = test_count + 1;
            if (got !== exp) begin
                error_count = error_count + 1;
                $display("[FAIL] %0s | esp=0x%02h obt=0x%02h", desc, exp, got);
            end
        end
    endtask

    task check_int;
        input integer    got;
        input integer    exp;
        input [8*36-1:0] desc;
        begin
            test_count = test_count + 1;
            if (got !== exp) begin
                error_count = error_count + 1;
                $display("[FAIL] %0s | esp=%0d obt=%0d", desc, exp, got);
            end
        end
    endtask

    initial begin
        $dumpfile("tb_du8.vcd");
        $dumpvars(0, tb_du8);

        test_count  = 0;
        error_count = 0;

        rst_n_1   = 1'b0;
        rst_n_2   = 1'b0;
        rst_n_3   = 1'b0;
        rst_n_4   = 1'b0;
        rst_n_5   = 1'b0;
        gpio_in_3 = 8'hA0; // Pines externos GPIO[7:4] = 1010

        $display("============================================================");
        $display(" Iniciando simulacion de sistema: tb_du8 (DU8-SKY130 E7)");
        $display("============================================================");

        // Liberar reset simultáneamente en todas las instancias
        repeat (3) @(posedge clk);
        @(negedge clk);
        rst_n_1 = 1'b1;
        rst_n_2 = 1'b1;
        rst_n_3 = 1'b1;
        rst_n_4 = 1'b1;
        rst_n_5 = 1'b1;

        // --------------------------------------------------------------------
        // TEST 1: prog01_add (Sec. 14)
        // --------------------------------------------------------------------
        cyc = 0;
        while (!halted_1 && cyc < 100) begin
            @(posedge clk); #10; cyc = cyc + 1;
        end
        check_int(halted_1, 1, "T1: prog01_add alcanzo HALT");
        check_u8(dut1.u_cpu.u_regs.r0,  8'h1E, "T1: R0 == 30 (1Eh)");
        check_u8(dut1.u_cpu.u_regs.acc, 8'h1E, "T1: ACC == 30 (1Eh)");

        // --------------------------------------------------------------------
        // TEST 2: prog02_counter_sum (1..10 = 55 = 37h)
        // --------------------------------------------------------------------
        cyc = 0;
        while (!halted_2 && cyc < 400) begin
            @(posedge clk); #10; cyc = cyc + 1;
        end
        check_int(halted_2, 1, "T2: prog02_counter_sum HALT");
        check_u8(dut2.u_cpu.u_regs.r0,  8'h0B, "T2: R0 contador final == 11");
        check_u8(dut2.u_cpu.u_regs.r1,  8'h37, "T2: R1 suma 1..10 == 55 (37h)");
        check_u8(dut2.u_cpu.u_regs.acc, 8'h37, "T2: ACC == 37h desde RAM[20h]");
        check_u8(dut2.u_ram.mem[6'h20], 8'h37, "T2: RAM[20h] == 37h");

        // --------------------------------------------------------------------
        // TEST 3: prog03_gpio_io (lectura 2-FF + escritura salidas)
        // --------------------------------------------------------------------
        cyc = 0;
        while (!halted_3 && cyc < 150) begin
            @(posedge clk); #10; cyc = cyc + 1;
        end
        check_int(halted_3, 1, "T3: prog03_gpio_io HALT");
        check_u8(gpio_oe_3,             8'h0F, "T3: gpio_oe == 0Fh");
        check_u8(gpio_out_3,            8'hA5, "T3: gpio_out == A5h");
        check_u8(dut3.u_cpu.u_regs.acc, 8'hA5, "T3: ACC == A5h");
        check_u8(dut3.u_ram.mem[6'h05], 8'hA0, "T3: RAM[05h] == A0h");

        // --------------------------------------------------------------------
        // TEST 4: prog04_timer_pwm (Timer 16b + W1C + PWM 40% en GPIO0)
        // --------------------------------------------------------------------
        cyc = 0;
        while (!halted_4 && cyc < 400) begin
            @(posedge clk); #10; cyc = cyc + 1;
        end
        check_int(halted_4, 1, "T4: prog04_timer_pwm HALT");
        check_u8(dut4.u_ram.mem[6'h00], 8'h00, "T4: TMR_STATUS limpio == 00h");
        check_u8(gpio_oe_4,             8'hFF, "T4: PWM fuerza gpio_oe[0]=1");
        check_u8(gpio_out_4[7:1],       7'h55, "T4: gpio_out[7:1] == AAh[7:1]");

        // Medir 5 periodos completos de PWM (5 x 10 = 50 ciclos): 40% -> 20 ciclos en alto
        pwm_highs = 0;
        for (k = 0; k < 50; k = k + 1) begin
            @(posedge clk);
            #10;
            if (gpio_out_4[0]) pwm_highs = pwm_highs + 1;
        end
        check_int(pwm_highs, 20, "T4: PWM GPIO0 duty 40% (20/50)");

        // --------------------------------------------------------------------
        // TEST 5: prog05_unmapped_edge (direcciones no asignadas)
        // --------------------------------------------------------------------
        cyc = 0;
        while (!halted_5 && cyc < 150) begin
            @(posedge clk); #10; cyc = cyc + 1;
        end
        check_int(halted_5, 1, "T5: prog05_unmapped HALT");
        check_u8(dut5.u_cpu.u_regs.r1,  8'h00, "T5: LD dir 40h -> 00h");
        check_u8(dut5.u_cpu.u_regs.r2,  8'h00, "T5: LD dir FEh -> 00h");
        check_u8(dut5.u_cpu.u_regs.acc, 8'h5A, "T5: RAM[3Fh] conservado 5Ah");

        // --------------------------------------------------------------------
        // TEST 6: Reset en caliente sobre dut1 y re-ejecución limpia
        // --------------------------------------------------------------------
        @(negedge clk);
        rst_n_1 = 1'b0;
        #100;
        check_int(halted_1, 0, "T6: Reset libera estado HALT");
        check_u8(dut1.u_cpu.u_regs.acc, 8'h00, "T6: Reset limpia ACC=00h");

        repeat (2) @(posedge clk);
        @(negedge clk);
        rst_n_1 = 1'b1;

        cyc = 0;
        while (!halted_1 && cyc < 100) begin
            @(posedge clk); #10; cyc = cyc + 1;
        end
        check_int(halted_1, 1, "T6: Re-ejecucion alcanza HALT");
        check_u8(dut1.u_cpu.u_regs.acc, 8'h1E, "T6: Re-ejecucion ACC == 1Eh");

        $display("============================================================");
        $display(" Pruebas ejecutadas : %0d", test_count);
        $display(" Errores detectados : %0d", error_count);
        if (error_count == 0) begin
            $display(" RESULTADO          : PASS (DU8-SKY130 SISTEMA COMPLETO OK)");
        end else begin
            $display(" RESULTADO          : FAIL");
        end
        $display("============================================================");

        $finish;
    end

endmodule

`default_nettype wire
