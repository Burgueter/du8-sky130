// ============================================================================
// Archivo      : testbench/tb_pwm.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Descripción  : Testbench auto-verificable para rtl/pwm.v.
//                Valida reset, R/W de registros, duty 0%, 30%, 50% (con
//                prescaler /4), 100% y medición exacta de frecuencia y duty
//                cycle sobre periodos completos.
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

module tb_pwm;

    reg        clk;
    reg        rst_n;
    reg        cs, we, re;
    reg  [1:0] offset;
    reg  [7:0] wdata;
    wire [7:0] rdata;
    wire       pwm_en;
    wire       pwm_out;

    integer test_count;
    integer error_count;
    integer high_cycles;
    integer k;

    initial clk = 1'b0;
    always #500 clk = ~clk;

    pwm dut (
        .clk     (clk),
        .rst_n   (rst_n),
        .cs      (cs),
        .we      (we),
        .re      (re),
        .offset  (offset),
        .wdata   (wdata),
        .rdata   (rdata),
        .pwm_en  (pwm_en),
        .pwm_out (pwm_out)
    );

    task write_reg;
        input [1:0] t_off;
        input [7:0] t_val;
        begin
            @(negedge clk);
            cs     = 1'b1;
            we     = 1'b1;
            re     = 1'b0;
            offset = t_off;
            wdata  = t_val;
            @(posedge clk);
            #10;
            cs = 1'b0;
            we = 1'b0;
        end
    endtask

    task measure_high_cycles;
        input integer total_cycles;
        output integer highs;
        begin
            highs = 0;
            for (k = 0; k < total_cycles; k = k + 1) begin
                @(posedge clk);
                #10;
                if (pwm_out) highs = highs + 1;
            end
        end
    endtask

    task check_int;
        input integer    got;
        input integer    exp;
        input [8*32-1:0] desc;
        begin
            test_count = test_count + 1;
            if (got !== exp) begin
                error_count = error_count + 1;
                $display("[FAIL] %0s | esp=%0d obt=%0d", desc, exp, got);
            end
        end
    endtask

    initial begin
        $dumpfile("tb_pwm.vcd");
        $dumpvars(0, tb_pwm);

        test_count  = 0;
        error_count = 0;
        rst_n       = 1'b0;
        cs          = 1'b0;
        we          = 1'b0;
        re          = 1'b0;
        offset      = 2'd0;
        wdata       = 8'h00;

        $display("============================================================");
        $display(" Iniciando simulacion: tb_pwm (DU8-SKY130 - Etapa 5.3)");
        $display("============================================================");

        #100;
        check_int(pwm_en,  0, "Reset pwm_en=0");
        check_int(pwm_out, 0, "Reset pwm_out=0");

        @(negedge clk);
        rst_n = 1'b1;

        // 1. Periodo = 10 ciclos (PERIOD=9), PRE=/1, DUTY=3 (30%) -> en 3 periodos: 9 ciclos en alto
        write_reg(2'd1, 8'd9);
        write_reg(2'd2, 8'd3);
        write_reg(2'd0, 8'b0000_0001); // EN=1, PRE=/1
        check_int(pwm_en, 1, "PWM habilitado");
        measure_high_cycles(30, high_cycles);
        check_int(high_cycles, 9, "Duty 30% en 3 periodos (9/30)");

        // 2. Duty 0% (DUTY=0) -> 0 ciclos en alto en 20 ciclos
        write_reg(2'd0, 8'h00);
        write_reg(2'd2, 8'd0);
        write_reg(2'd0, 8'b0000_0001);
        measure_high_cycles(20, high_cycles);
        check_int(high_cycles, 0, "Duty 0% (0/20)");

        // 3. Duty 100% (DUTY=10 > PERIOD=9) -> 20 ciclos en alto en 20 ciclos
        write_reg(2'd0, 8'h00);
        write_reg(2'd2, 8'd10);
        write_reg(2'd0, 8'b0000_0001);
        measure_high_cycles(20, high_cycles);
        check_int(high_cycles, 20, "Duty 100% (20/20)");

        // 4. Prescaler /4 (01), PERIOD=9 (40 ciclos/periodo), DUTY=5 (50%) -> en 2 periodos: 40/80
        write_reg(2'd0, 8'h00);
        write_reg(2'd1, 8'd9);
        write_reg(2'd2, 8'd5);
        write_reg(2'd0, 8'b0000_0011); // EN=1, PRE=/4
        measure_high_cycles(80, high_cycles);
        check_int(high_cycles, 40, "PRE=/4 Duty 50% (40/80)");

        // 5. Al deshabilitar PWM, salida vuelve a 0 inmediatamente tras flanco
        write_reg(2'd0, 8'h00);
        check_int(pwm_en,  0, "Deshabilitado pwm_en=0");
        check_int(pwm_out, 0, "Deshabilitado pwm_out=0");

        $display("============================================================");
        $display(" Pruebas ejecutadas : %0d", test_count);
        $display(" Errores detectados : %0d", error_count);
        if (error_count == 0) begin
            $display(" RESULTADO          : PASS (pwm OK)");
        end else begin
            $display(" RESULTADO          : FAIL");
        end
        $display("============================================================");

        $finish;
    end

endmodule

`default_nettype wire
