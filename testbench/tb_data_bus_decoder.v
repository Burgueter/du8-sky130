// ============================================================================
// Archivo      : testbench/tb_data_bus_decoder.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Descripción  : Testbench auto-verificable para rtl/data_bus_decoder.v.
//                Barre las 256 direcciones (00h-FFh) validando exclusión mutua
//                de chip selects, offsets exactos y retorno 00h en huecos.
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

module tb_data_bus_decoder;

    reg  [7:0] data_addr;
    wire       cs_ram, cs_gpio, cs_tmr, cs_pwm;
    wire [1:0] gpio_offset;
    wire [2:0] tmr_offset;
    wire [1:0] pwm_offset;
    wire [7:0] data_rdata;

    integer test_count;
    integer error_count;
    integer a;

    data_bus_decoder dut (
        .data_addr   (data_addr),
        .rdata_ram   (8'h11),
        .rdata_gpio  (8'h22),
        .rdata_tmr   (8'h33),
        .rdata_pwm   (8'h44),
        .cs_ram      (cs_ram),
        .cs_gpio     (cs_gpio),
        .cs_tmr      (cs_tmr),
        .cs_pwm      (cs_pwm),
        .gpio_offset (gpio_offset),
        .tmr_offset  (tmr_offset),
        .pwm_offset  (pwm_offset),
        .data_rdata  (data_rdata)
    );

    initial begin
        $dumpfile("tb_data_bus_decoder.vcd");
        $dumpvars(0, tb_data_bus_decoder);

        test_count  = 0;
        error_count = 0;

        $display("============================================================");
        $display(" Iniciando simulacion: tb_data_bus_decoder (Etapa 5.4)");
        $display("============================================================");

        for (a = 0; a < 256; a = a + 1) begin
            data_addr = a[7:0];
            #10;
            test_count = test_count + 1;

            if (a <= 8'h3F) begin
                if ({cs_ram, cs_gpio, cs_tmr, cs_pwm} !== 4'b1000 || data_rdata !== 8'h11) begin
                    error_count = error_count + 1;
                    $display("[FAIL] RAM addr=0x%02h", a);
                end
            end else if (a >= 8'hF0 && a <= 8'hF2) begin
                if ({cs_ram, cs_gpio, cs_tmr, cs_pwm} !== 4'b0100 ||
                    gpio_offset !== (a - 8'hF0) || data_rdata !== 8'h22) begin
                    error_count = error_count + 1;
                    $display("[FAIL] GPIO addr=0x%02h off=%0d", a, gpio_offset);
                end
            end else if (a >= 8'hF3 && a <= 8'hF8) begin
                if ({cs_ram, cs_gpio, cs_tmr, cs_pwm} !== 4'b0010 ||
                    tmr_offset !== (a - 8'hF3) || data_rdata !== 8'h33) begin
                    error_count = error_count + 1;
                    $display("[FAIL] TMR addr=0x%02h off=%0d", a, tmr_offset);
                end
            end else if (a >= 8'hF9 && a <= 8'hFB) begin
                if ({cs_ram, cs_gpio, cs_tmr, cs_pwm} !== 4'b0001 ||
                    pwm_offset !== (a - 8'hF9) || data_rdata !== 8'h44) begin
                    error_count = error_count + 1;
                    $display("[FAIL] PWM addr=0x%02h off=%0d", a, pwm_offset);
                end
            end else begin
                if ({cs_ram, cs_gpio, cs_tmr, cs_pwm} !== 4'b0000 || data_rdata !== 8'h00) begin
                    error_count = error_count + 1;
                    $display("[FAIL] Unmapped addr=0x%02h rdata=0x%02h", a, data_rdata);
                end
            end
        end

        $display("============================================================");
        $display(" Pruebas ejecutadas : %0d", test_count);
        $display(" Errores detectados : %0d", error_count);
        if (error_count == 0) begin
            $display(" RESULTADO          : PASS (data_bus_decoder 256 dirs OK)");
        end else begin
            $display(" RESULTADO          : FAIL");
        end
        $display("============================================================");

        $finish;
    end

endmodule

`default_nettype wire
