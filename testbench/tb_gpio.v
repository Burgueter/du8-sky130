// ============================================================================
// Archivo      : testbench/tb_gpio.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Descripción  : Testbench auto-verificable para rtl/gpio.v.
//                Valida reset, R/W de GPIO_DIR y GPIO_OUT, protección RO de
//                GPIO_IN, sincronizador 2-FF y multiplexación PWM en GPIO0.
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

module tb_gpio;

    reg        clk;
    reg        rst_n;
    reg        cs, we, re;
    reg  [1:0] offset;
    reg  [7:0] wdata;
    wire [7:0] rdata;
    reg        pwm_en, pwm_out;
    reg  [7:0] gpio_in;
    wire [7:0] gpio_out;
    wire [7:0] gpio_oe;

    integer test_count;
    integer error_count;

    initial clk = 1'b0;
    always #500 clk = ~clk;

    gpio dut (
        .clk      (clk),
        .rst_n    (rst_n),
        .cs       (cs),
        .we       (we),
        .re       (re),
        .offset   (offset),
        .wdata    (wdata),
        .rdata    (rdata),
        .pwm_en   (pwm_en),
        .pwm_out  (pwm_out),
        .gpio_in  (gpio_in),
        .gpio_out (gpio_out),
        .gpio_oe  (gpio_oe)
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

    task check_reg;
        input [1:0]      t_off;
        input [7:0]      exp_val;
        input [8*32-1:0] desc;
        begin
            cs     = 1'b1;
            re     = 1'b1;
            we     = 1'b0;
            offset = t_off;
            #20;
            test_count = test_count + 1;
            if (rdata !== exp_val) begin
                error_count = error_count + 1;
                $display("[FAIL] %0s | off=%0d esp=0x%02h obt=0x%02h", desc, t_off, exp_val, rdata);
            end
            cs = 1'b0;
            re = 1'b0;
        end
    endtask

    task check_pins;
        input [7:0]      exp_out;
        input [7:0]      exp_oe;
        input [8*32-1:0] desc;
        begin
            #10;
            test_count = test_count + 1;
            if ((gpio_out !== exp_out) || (gpio_oe !== exp_oe)) begin
                error_count = error_count + 1;
                $display("[FAIL] %0s | esp=(out:%02h oe:%02h) obt=(out:%02h oe:%02h)",
                         desc, exp_out, exp_oe, gpio_out, gpio_oe);
            end
        end
    endtask

    initial begin
        $dumpfile("tb_gpio.vcd");
        $dumpvars(0, tb_gpio);

        test_count  = 0;
        error_count = 0;
        rst_n       = 1'b0;
        cs          = 1'b0;
        we          = 1'b0;
        re          = 1'b0;
        offset      = 2'd0;
        wdata       = 8'h00;
        pwm_en      = 1'b0;
        pwm_out     = 1'b0;
        gpio_in     = 8'h00;

        $display("============================================================");
        $display(" Iniciando simulacion: tb_gpio (DU8-SKY130 - Etapa 5.1)");
        $display("============================================================");

        // 1. Reset: todo entrada (oe=00h), salidas 00h
        #100;
        check_pins(8'h00, 8'h00, "Reset pins");
        check_reg(2'd0, 8'h00, "Reset GPIO_DIR");
        check_reg(2'd1, 8'h00, "Reset GPIO_OUT");
        check_reg(2'd2, 8'h00, "Reset GPIO_IN");

        @(negedge clk);
        rst_n = 1'b1;

        // 2. Configurar dirección y salidas
        write_reg(2'd0, 8'h0F); // GPIO0-3 salida, GPIO4-7 entrada
        write_reg(2'd1, 8'hA5);
        check_reg(2'd0, 8'h0F, "Lectura GPIO_DIR=0Fh");
        check_reg(2'd1, 8'hA5, "Lectura GPIO_OUT=A5h");
        check_pins(8'hA5, 8'h0F, "Pines modo GPIO");

        // 3. Sincronizador 2-FF en gpio_in (tarda 2 flancos positivos)
        gpio_in = 8'hC3;
        @(posedge clk); #10;
        check_reg(2'd2, 8'h00, "GPIO_IN tras 1er flanco aun 00h");
        @(posedge clk); #10;
        check_reg(2'd2, 8'hC3, "GPIO_IN sincronizado tras 2do");

        // 4. Intentar escribir en GPIO_IN (RO) no debe alterar nada
        write_reg(2'd2, 8'hFF);
        check_reg(2'd2, 8'hC3, "GPIO_IN protege escritura RO");

        // 5. Prioridad de PWM sobre GPIO0 (incluso con GPIO_DIR[0]=0)
        write_reg(2'd0, 8'h0E); // GPIO0=entrada, GPIO1-3=salida
        write_reg(2'd1, 8'h04); // GPIO0_OUT=0, GPIO2_OUT=1
        check_pins(8'h04, 8'h0E, "GPIO0 entrada antes de PWM");

        pwm_en  = 1'b1;
        pwm_out = 1'b1;
        check_pins(8'h05, 8'h0F, "PWM activo fuerza GPIO0=1,oe=1");

        pwm_out = 1'b0;
        check_pins(8'h04, 8'h0F, "PWM=0 mantiene oe[0]=1,out[0]=0");

        pwm_en = 1'b0;
        check_pins(8'h04, 8'h0E, "Al apagar PWM vuelve GPIO_DIR");

        $display("============================================================");
        $display(" Pruebas ejecutadas : %0d", test_count);
        $display(" Errores detectados : %0d", error_count);
        if (error_count == 0) begin
            $display(" RESULTADO          : PASS (gpio OK)");
        end else begin
            $display(" RESULTADO          : FAIL");
        end
        $display("============================================================");

        $finish;
    end

endmodule

`default_nettype wire
