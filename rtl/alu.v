// ============================================================================
// Archivo      : rtl/alu.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Módulo       : alu
// Descripción  : Unidad Aritmético-Lógica combinacional de 8 bits con 10
//                operaciones, generación de banderas (Z, C, N) y comportamiento
//                determinista en reset activo en bajo (rst_n = 0).
//                Código 100% sintetizable para Yosys / OpenLane 2 (sky130_fd_sc_hd).
// Convenciones : - ADD / INC : flag_c = 1 cuando hay acarreo (resultado > 255).
//                - SUB / DEC / CMP : flag_c = 1 cuando hay préstamo (borrow).
//                - AND / OR / XOR / NOT / PASS : flag_c = 0.
//                - Operaciones unarias (NOT, INC, DEC, PASS) operan sobre 'a'.
//                - En reset (rst_n == 0): result=00h, flag_z=0, flag_c=0, flag_n=0.
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

`include "du8_defs.vh"

module alu (
    input  wire       rst_n,    // Reset activo en bajo (fuerza salidas a 0)
    input  wire [7:0] a,        // Operando A de 8 bits (Rd o operando unario)
    input  wire [7:0] b,        // Operando B de 8 bits (Rs)
    input  wire [3:0] alu_op,   // Código de operación (ver rtl/du8_defs.vh)
    output reg  [7:0] result,   // Resultado de 8 bits
    output reg        flag_z,   // Bandera Zero: 1 si result == 8'h00 (con rst_n=1)
    output reg        flag_c,   // Bandera Carry (ADD/INC) o Borrow (SUB/DEC/CMP)
    output reg        flag_n    // Bandera Negative: bit 7 de result (con rst_n=1)
);

    // Registro temporal de 9 bits para capturar acarreo/préstamo sin latches
    reg [8:0] ext_res;

    always @(*) begin
        // Valores por defecto: evitan inferencia de latches involuntarios
        ext_res = 9'd0;
        result  = 8'h00;
        flag_c  = 1'b0;
        flag_z  = 1'b0;
        flag_n  = 1'b0;

        if (!rst_n) begin
            // Estado determinista bajo reset
            result = 8'h00;
            flag_c = 1'b0;
            flag_z = 1'b0;
            flag_n = 1'b0;
        end else begin
            case (alu_op)
                `ALU_ADD: begin
                    ext_res = {1'b0, a} + {1'b0, b};
                    result  = ext_res[7:0];
                    flag_c  = ext_res[8];
                end

                `ALU_SUB: begin
                    ext_res = {1'b0, a} - {1'b0, b};
                    result  = ext_res[7:0];
                    flag_c  = ext_res[8]; // 1 si a < b (borrow)
                end

                `ALU_AND: begin
                    result = a & b;
                    flag_c = 1'b0;
                end

                `ALU_OR: begin
                    result = a | b;
                    flag_c = 1'b0;
                end

                `ALU_XOR: begin
                    result = a ^ b;
                    flag_c = 1'b0;
                end

                `ALU_NOT: begin
                    result = ~a;
                    flag_c = 1'b0;
                end

                `ALU_INC: begin
                    ext_res = {1'b0, a} + 9'd1;
                    result  = ext_res[7:0];
                    flag_c  = ext_res[8]; // 1 si a == 8'hFF
                end

                `ALU_DEC: begin
                    ext_res = {1'b0, a} - 9'd1;
                    result  = ext_res[7:0];
                    flag_c  = ext_res[8]; // 1 si a == 8'h00 (borrow)
                end

                `ALU_CMP: begin
                    // Misma resta que SUB; la CPU inhibe la escritura en Rd
                    ext_res = {1'b0, a} - {1'b0, b};
                    result  = ext_res[7:0];
                    flag_c  = ext_res[8]; // 1 si a < b (borrow)
                end

                `ALU_PASS: begin
                    result = a;
                    flag_c = 1'b0;
                end

                default: begin
                    // Opcodes reservados (10..15): salida segura y determinista
                    result = 8'h00;
                    flag_c = 1'b0;
                end
            endcase

            flag_z = (result == 8'h00);
            flag_n = result[7];
        end
    end

endmodule

`default_nettype wire
