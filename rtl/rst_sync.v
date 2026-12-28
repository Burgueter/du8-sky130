// ============================================================================
// Archivo      : rtl/rst_sync.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Módulo       : rst_sync
// Descripción  : Sincronizador de reset de 2 flip-flops (aserción asíncrona,
//                liberación síncrona) para evitar metaestabilidad al liberar
//                RESET_N respecto al reloj del sistema.
//                Código 100% sintetizable para Yosys / OpenLane 2 (sky130_fd_sc_hd).
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

module rst_sync (
    input  wire clk,        // Reloj del sistema (1 MHz nominal)
    input  wire ext_rst_n,  // Reset externo asíncrono activo en bajo
    output wire sync_rst_n  // Reset interno sincronizado en liberación
);

    reg [1:0] sync_ff;

    always @(posedge clk or negedge ext_rst_n) begin
        if (!ext_rst_n) begin
            sync_ff <= 2'b00;
        end else begin
            sync_ff <= {sync_ff[0], 1'b1};
        end
    end

    assign sync_rst_n = sync_ff[1];

endmodule

`default_nettype wire
