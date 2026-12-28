// ============================================================================
// Archivo      : rtl/rom.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Módulo       : rom
// Descripción  : Memoria ROM de programa de 256 x 16 bits (espacio Harvard).
//                - Implementación ASIC sintetizable (por defecto): Mask-ROM
//                  combinacional mediante case(addr) usando rtl/rom_contents.vh.
//                  Las posiciones no definidas retornan HALT (16'hF000).
//                - Modo simulación (`ifdef SIMULATION): carga archivo externo
//                  mediante $readmemh(ROM_FILE, mem) para suites de prueba.
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

module rom #(
    parameter ROM_FILE = ""
) (
    input  wire [7:0]  addr,  // Dirección de instrucción (00h-FFh)
    output wire [15:0] data   // Palabra de instrucción de 16 bits
);

`ifdef SIMULATION
    // ------------------------------------------------------------------------
    // SOLO SIMULACIÓN: carga dinámica mediante $readmemh si ROM_FILE != ""
    // ------------------------------------------------------------------------
    reg [15:0] mem [0:255];
    integer idx;

    initial begin
        for (idx = 0; idx < 256; idx = idx + 1) begin
            mem[idx] = 16'hF000; // HALT por defecto en posiciones no usadas
        end
        if (ROM_FILE != "") begin
            $readmemh(ROM_FILE, mem);
        end
    end

    assign data = mem[addr];
`else
    // ------------------------------------------------------------------------
    // CÓDIGO SINTETIZABLE ASIC (SKY130A - sky130_fd_sc_hd): Mask-ROM fija
    // ------------------------------------------------------------------------
    reg [15:0] rom_word;

    always @(*) begin
        case (addr)
            `include "rom_contents.vh"
            default: rom_word = 16'hF000; // HALT seguro en direcciones no usadas
        endcase
    end

    assign data = rom_word;
`endif

endmodule

`default_nettype wire
