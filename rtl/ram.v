// ============================================================================
// Archivo      : rtl/ram.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Módulo       : ram
// Descripción  : Memoria RAM interna de 64 x 8 bits implementada con flip-flops
//                (512 FFs, sin macro SRAM externa en DU8 v1).
//                - Reset asíncrono activo en bajo: limpia las 64 posiciones a 00h.
//                - Escritura síncrona en flanco positivo cuando (cs && we).
//                - Lectura combinacional cuando (cs && re); devuelve 00h si no.
//                - En lectura/escritura simultánea (cs && we && re): antes del
//                  flanco positivo rdata presenta el valor anterior; tras el
//                  flanco se actualiza mem[addr] y rdata refleja wdata.
//                Código 100% sintetizable para Yosys / OpenLane 2 (sky130_fd_sc_hd).
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

module ram (
    input  wire       clk,    // Reloj del sistema (1 MHz nominal)
    input  wire       rst_n,  // Reset asíncrono activo en bajo
    input  wire       cs,     // Selección de bloque RAM (direcciones 00h-3Fh)
    input  wire       we,     // Habilitación de escritura síncrona
    input  wire       re,     // Habilitación de lectura
    input  wire [5:0] addr,   // Dirección de 6 bits (0..63)
    input  wire [7:0] wdata,  // Dato de entrada de 8 bits
    output wire [7:0] rdata   // Dato leído de 8 bits (00h si !(cs && re))
);

    reg [7:0] mem [0:63];
    integer i;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (i = 0; i < 64; i = i + 1) begin
                mem[i] <= 8'h00;
            end
        end else if (cs && we) begin
            mem[addr] <= wdata;
        end
    end

    assign rdata = (cs && re) ? mem[addr] : 8'h00;

endmodule

`default_nettype wire
