// ============================================================================
// Archivo      : rtl/register_bank.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Módulo       : register_bank
// Descripción  : Banco de 8 registros generales (R0-R7) + acumulador (ACC),
//                cada uno de 8 bits. Dos puertos de lectura combinacionales
//                y un puerto de escritura síncrono. Reset asíncrono activo en bajo.
//                Direcciones reservadas (9h-Fh): lectura devuelve 00h y
//                escritura se ignora sin afectar registros existentes.
//                Código 100% sintetizable para Yosys / OpenLane 2 (sky130_fd_sc_hd).
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

`include "du8_defs.vh"

module register_bank (
    input  wire       clk,      // Reloj del sistema (1 MHz nominal)
    input  wire       rst_n,    // Reset asíncrono activo en bajo
    input  wire       we,       // Habilitación de escritura síncrona
    input  wire [3:0] waddr,    // Dirección de escritura (0h-7h: R0-R7, 8h: ACC)
    input  wire [7:0] wdata,    // Dato de 8 bits a escribir
    input  wire [3:0] ra_addr,  // Dirección de lectura puerto A
    input  wire [3:0] rb_addr,  // Dirección de lectura puerto B
    output reg  [7:0] ra_data,  // Dato leído por puerto A
    output reg  [7:0] rb_data   // Dato leído por puerto B
);

    // 9 registros explícitos de 8 bits (72 flip-flops) visibles en GTKWave
    reg [7:0] r0;
    reg [7:0] r1;
    reg [7:0] r2;
    reg [7:0] r3;
    reg [7:0] r4;
    reg [7:0] r5;
    reg [7:0] r6;
    reg [7:0] r7;
    reg [7:0] acc;

    // Escritura síncrona con reset asíncrono activo en bajo
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            r0  <= 8'h00;
            r1  <= 8'h00;
            r2  <= 8'h00;
            r3  <= 8'h00;
            r4  <= 8'h00;
            r5  <= 8'h00;
            r6  <= 8'h00;
            r7  <= 8'h00;
            acc <= 8'h00;
        end else if (we) begin
            case (waddr)
                `REG_R0:  r0  <= wdata;
                `REG_R1:  r1  <= wdata;
                `REG_R2:  r2  <= wdata;
                `REG_R3:  r3  <= wdata;
                `REG_R4:  r4  <= wdata;
                `REG_R5:  r5  <= wdata;
                `REG_R6:  r6  <= wdata;
                `REG_R7:  r7  <= wdata;
                `REG_ACC: acc <= wdata;
                default:  ; // Códigos reservados 9h-Fh: escritura ignorada
            endcase
        end
    end

    // Puerto de lectura combinacional A
    always @(*) begin
        case (ra_addr)
            `REG_R0:  ra_data = r0;
            `REG_R1:  ra_data = r1;
            `REG_R2:  ra_data = r2;
            `REG_R3:  ra_data = r3;
            `REG_R4:  ra_data = r4;
            `REG_R5:  ra_data = r5;
            `REG_R6:  ra_data = r6;
            `REG_R7:  ra_data = r7;
            `REG_ACC: ra_data = acc;
            default:  ra_data = 8'h00;
        endcase
    end

    // Puerto de lectura combinacional B
    always @(*) begin
        case (rb_addr)
            `REG_R0:  rb_data = r0;
            `REG_R1:  rb_data = r1;
            `REG_R2:  rb_data = r2;
            `REG_R3:  rb_data = r3;
            `REG_R4:  rb_data = r4;
            `REG_R5:  rb_data = r5;
            `REG_R6:  rb_data = r6;
            `REG_R7:  rb_data = r7;
            `REG_ACC: rb_data = acc;
            default:  rb_data = 8'h00;
        endcase
    end

endmodule

`default_nettype wire
