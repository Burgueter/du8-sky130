// ============================================================================
// Archivo      : rtl/program_counter.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Módulo       : program_counter
// Descripción  : Contador de programa (PC) de 8 bits direccionando 256 palabras
//                de ROM (00h-FFh). Reset asíncrono activo en bajo a 00h.
//                Prioridad síncrona: pc_load > pc_inc > retención.
//                Código 100% sintetizable para Yosys / OpenLane 2 (sky130_fd_sc_hd).
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

module program_counter (
    input  wire       clk,          // Reloj del sistema (1 MHz nominal)
    input  wire       rst_n,        // Reset asíncrono activo en bajo
    input  wire       pc_inc,       // Incrementa PC en +1 (wrap FFh -> 00h)
    input  wire       pc_load,      // Carga pc_load_val (prioridad sobre pc_inc)
    input  wire [7:0] pc_load_val,  // Dirección destino para saltos (JMP/JZ/JNZ)
    output reg  [7:0] pc            // Dirección actual de instrucción (00h-FFh)
);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pc <= 8'h00;
        end else if (pc_load) begin
            pc <= pc_load_val;
        end else if (pc_inc) begin
            pc <= pc + 8'd1;
        end
    end

endmodule

`default_nettype wire
