// ============================================================================
// Archivo      : testbench/tb_du8_gls.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Descripción  : Simulación post-síntesis (Gate-Level Simulation, funcional)
//                del netlist mapeado a celdas sky130_fd_sc_hd
//                (physical_design/reports/du8_top_synth.v) observando
//                exclusivamente los pines externos de du8_top.
// ============================================================================

`timescale 1ns/1ps

module tb_du8_gls;

    reg        clk;
    reg        rst_n;
    reg  [7:0] gpio_in;
    wire [7:0] gpio_out;
    wire [7:0] gpio_oe;
    wire       halted;

    integer test_count;
    integer error_count;
    integer cyc;
    integer pwm_highs;
    integer k;

    initial clk = 1'b0;
    always #500 clk = ~clk;

    du8_top dut (
        .clk      (clk),
        .rst_n    (rst_n),
        .gpio_in  (gpio_in),
        .gpio_out (gpio_out),
        .gpio_oe  (gpio_oe),
        .halted   (halted)
    );

    initial begin
        $dumpfile("tb_du8_gls.vcd");
        $dumpvars(0, tb_du8_gls);

        test_count  = 0;
        error_count = 0;
        rst_n       = 1'b0;
        gpio_in     = 8'h05; // (05h & 0Fh) ^ 0Ah = 0Fh -> gpio_out[3:1] == 3'b111

        $display("============================================================");
        $display(" Iniciando Gate-Level Simulation (SKY130A sky130_fd_sc_hd)");
        $display("============================================================");

        repeat (3) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;

        cyc = 0;
        while (!halted && cyc < 500) begin
            @(posedge clk); #10; cyc = cyc + 1;
        end

        test_count = test_count + 1;
        if (!halted) begin
            error_count = error_count + 1;
            $display("[FAIL] GLS: du8_top sintetizado no alcanzo HALT");
        end

        test_count = test_count + 1;
        if (gpio_oe !== 8'h0F) begin
            error_count = error_count + 1;
            $display("[FAIL] GLS: gpio_oe esp=0x0F obt=0x%02h", gpio_oe);
        end

        test_count = test_count + 1;
        if (gpio_out[3:1] !== 3'b111) begin
            error_count = error_count + 1;
            $display("[FAIL] GLS: gpio_out[3:1] esp=111 obt=%03b", gpio_out[3:1]);
        end

        // Medir 3 periodos completos del PWM en GPIO0 (3 x 20 = 60 ciclos -> 30 en alto)
        pwm_highs = 0;
        for (k = 0; k < 60; k = k + 1) begin
            @(posedge clk); #10;
            if (gpio_out[0]) pwm_highs = pwm_highs + 1;
        end
        test_count = test_count + 1;
        if (pwm_highs !== 30) begin
            error_count = error_count + 1;
            $display("[FAIL] GLS: PWM 50%% esp=30/60 obt=%0d/60", pwm_highs);
        end

        $display("============================================================");
        $display(" Pruebas ejecutadas : %0d", test_count);
        $display(" Errores detectados : %0d", error_count);
        if (error_count == 0) begin
            $display(" RESULTADO          : PASS (GLS SKY130A du8_top_synth OK)");
        end else begin
            $display(" RESULTADO          : FAIL");
        end
        $display("============================================================");

        $finish;
    end

endmodule
