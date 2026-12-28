// ============================================================================
// Archivo      : rtl/data_bus_decoder.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Módulo       : data_bus_decoder
// Descripción  : Decodificador del bus de datos de 8 bits (sin triestado).
//                Separado en dos bloques combinacionales independientes
//                (decodificación de dirección y multiplexor de lectura) para
//                evitar lazos de sensibilidad delta-cycle con los esclavos.
//                Mapa de direcciones (ADR-001 D3):
//                  00h - 3Fh : RAM (64 bytes)
//                  40h - EFh : No asignado (lectura 00h, escritura ignorada)
//                  F0h - F2h : GPIO (offset 0..2)
//                  F3h - F8h : Timer 16-bit (offset 0..5)
//                  F9h - FBh : PWM 8-bit (offset 0..2)
//                  FCh - FFh : Reservado (lectura 00h, escritura ignorada)
//                Código 100% sintetizable para Yosys / OpenLane 2 (sky130_fd_sc_hd).
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

module data_bus_decoder (
    input  wire [7:0] data_addr,
    // Datos leídos desde cada esclavo
    input  wire [7:0] rdata_ram,
    input  wire [7:0] rdata_gpio,
    input  wire [7:0] rdata_tmr,
    input  wire [7:0] rdata_pwm,
    // Chip selects mutuamente excluyentes
    output reg        cs_ram,
    output reg        cs_gpio,
    output reg        cs_tmr,
    output reg        cs_pwm,
    // Offsets internos para periféricos
    output reg  [1:0] gpio_offset,
    output reg  [2:0] tmr_offset,
    output reg  [1:0] pwm_offset,
    // Dato multiplexado hacia la CPU
    output reg  [7:0] data_rdata
);

    wire [3:0] low_nib;
    assign low_nib = data_addr[3:0];

    // Bloque 1: Decodificación pura de dirección (solo depende de data_addr)
    always @(*) begin
        cs_ram      = 1'b0;
        cs_gpio     = 1'b0;
        cs_tmr      = 1'b0;
        cs_pwm      = 1'b0;
        gpio_offset = 2'd0;
        tmr_offset  = 3'd0;
        pwm_offset  = 2'd0;

        if (data_addr[7:6] == 2'b00) begin
            cs_ram = 1'b1;
        end else if (data_addr[7:4] == 4'hF) begin
            if (low_nib <= 4'h2) begin
                cs_gpio     = 1'b1;
                gpio_offset = low_nib[1:0];
            end else if ((low_nib >= 4'h3) && (low_nib <= 4'h8)) begin
                cs_tmr = 1'b1;
                case (low_nib)
                    4'h3:    tmr_offset = 3'd0;
                    4'h4:    tmr_offset = 3'd1;
                    4'h5:    tmr_offset = 3'd2;
                    4'h6:    tmr_offset = 3'd3;
                    4'h7:    tmr_offset = 3'd4;
                    default: tmr_offset = 3'd5;
                endcase
            end else if ((low_nib >= 4'h9) && (low_nib <= 4'hB)) begin
                cs_pwm = 1'b1;
                case (low_nib)
                    4'h9:    pwm_offset = 2'd0;
                    4'hA:    pwm_offset = 2'd1;
                    default: pwm_offset = 2'd2;
                endcase
            end
        end
    end

    // Bloque 2: Multiplexor de retorno de datos (sin retroalimentar cs_*)
    always @(*) begin
        if (cs_ram) begin
            data_rdata = rdata_ram;
        end else if (cs_gpio) begin
            data_rdata = rdata_gpio;
        end else if (cs_tmr) begin
            data_rdata = rdata_tmr;
        end else if (cs_pwm) begin
            data_rdata = rdata_pwm;
        end else begin
            data_rdata = 8'h00;
        end
    end

endmodule

`default_nettype wire
