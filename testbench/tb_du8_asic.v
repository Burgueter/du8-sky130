// ============================================================================
// Archivo      : testbench/tb_du8_asic.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Descripción  : Verifica rtl/du8_top.v SIN -DSIMULATION (usando exactamente
//                la Mask-ROM sintetizable rtl/rom_contents.vh de prog06_asic_demo).
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

module tb_du8_asic;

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
        $dumpfile("tb_du8_asic.vcd");
        $dumpvars(0, tb_du8_asic);

        test_count  = 0;
        error_count = 0;
        rst_n       = 1'b0;
        gpio_in     = 8'h05; // Nibble bajo = 05h -> 05h ^ 0Ah = 0Fh en ACC y GPIO_OUT

        $display("============================================================");
        $display(" Iniciando simulacion Mask-ROM ASIC: tb_du8_asic (Etapa 7)");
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
            $display("[FAIL] Mask-ROM demo no alcanzo HALT");
        end

        // ACC debe ser (05h & 0Fh) ^ 0Ah = 0Fh
        test_count = test_count + 1;
        if (dut.u_cpu.u_regs.acc !== 8'h0F) begin
            error_count = error_count + 1;
            $display("[FAIL] ACC esp=0x0F obt=0x%02h", dut.u_cpu.u_regs.acc);
        end

        // gpio_oe = 0Fh (GPIO[3:0] salida incluyendo GPIO0 PWM)
        test_count = test_count + 1;
        if (gpio_oe !== 8'h0F) begin
            error_count = error_count + 1;
            $display("[FAIL] gpio_oe esp=0x0F obt=0x%02h", gpio_oe);
        end

        // PWM en GPIO0: PERIOD=19 (20 ciclos), DUTY=10 -> 50% (30/60 ciclos en 3 periodos)
        pwm_highs = 0;
        for (k = 0; k < 60; k = k + 1) begin
            @(posedge clk); #10;
            if (gpio_out[0]) pwm_highs = pwm_highs + 1;
        end
        test_count = test_count + 1;
        if (pwm_highs !== 30) begin
            error_count = error_count + 1;
            $display("[FAIL] PWM Mask-ROM 50%% esp=30/60 obt=%0d/60", pwm_highs);
        end

        $display("============================================================");
        $display(" Pruebas ejecutadas : %0d", test_count);
        $display(" Errores detectados : %0d", error_count);
        if (error_count == 0) begin
            $display(" RESULTADO          : PASS (Mask-ROM ASIC du8_top OK)");
        end else begin
            $display(" RESULTADO          : FAIL");
        end
        $display("============================================================");

        $finish;
    end

endmodule

`default_nettype wire
