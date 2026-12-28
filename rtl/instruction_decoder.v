// ============================================================================
// Archivo      : rtl/instruction_decoder.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Módulo       : instruction_decoder
// Descripción  : Decodificador combinacional puro de instrucciones de 16 bits
//                (IR[15:0]) para el ISA original de 16 opcodes de DU8 v1.
//                Extrae campos (opcode, rd, rs, imm8), selecciona operación
//                ALU y genera señales de clasificación de instrucción sin latches.
//                Código 100% sintetizable para Yosys / OpenLane 2 (sky130_fd_sc_hd).
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

`include "du8_defs.vh"

module instruction_decoder (
    input  wire [15:0] ir,             // Palabra de instrucción de 16 bits
    output wire [3:0]  opcode,         // Código de operación IR[15:12]
    output wire [3:0]  rd,             // Registro destino / fuente ST IR[11:8]
    output wire [3:0]  rs,             // Registro fuente secundario IR[7:4]
    output wire [7:0]  imm8,           // Inmediato o dirección de 8 bits IR[7:0]
    output reg  [3:0]  alu_op,         // Operación ALU correspondiente
    output reg         is_nop,
    output reg         is_ldi,
    output reg         is_mov,
    output reg         is_alu_wb,      // ADD, SUB, AND, OR, XOR, NOT (escriben Rd)
    output reg         is_cmp,         // CMP (actualiza FLAGS, no escribe Rd)
    output reg         is_ld,
    output reg         is_st,
    output reg         is_jmp,
    output reg         is_jz,
    output reg         is_jnz,
    output reg         is_halt,
    output reg         updates_flags   // 1 si la instrucción actualiza Z, C, N
);

    assign opcode = ir[15:12];
    assign rd     = ir[11:8];
    assign rs     = ir[7:4];
    assign imm8   = ir[7:0];

    always @(*) begin
        // Valores por defecto: evitan latches involuntarios
        alu_op        = `ALU_PASS;
        is_nop        = 1'b0;
        is_ldi        = 1'b0;
        is_mov        = 1'b0;
        is_alu_wb     = 1'b0;
        is_cmp        = 1'b0;
        is_ld         = 1'b0;
        is_st         = 1'b0;
        is_jmp        = 1'b0;
        is_jz         = 1'b0;
        is_jnz        = 1'b0;
        is_halt       = 1'b0;
        updates_flags = 1'b0;

        case (opcode)
            `OP_NOP: begin
                is_nop = 1'b1;
            end

            `OP_LDI: begin
                is_ldi = 1'b1;
            end

            `OP_MOV: begin
                is_mov = 1'b1;
                alu_op = `ALU_PASS;
            end

            `OP_ADD: begin
                is_alu_wb     = 1'b1;
                updates_flags = 1'b1;
                alu_op        = `ALU_ADD;
            end

            `OP_SUB: begin
                is_alu_wb     = 1'b1;
                updates_flags = 1'b1;
                alu_op        = `ALU_SUB;
            end

            `OP_AND: begin
                is_alu_wb     = 1'b1;
                updates_flags = 1'b1;
                alu_op        = `ALU_AND;
            end

            `OP_OR: begin
                is_alu_wb     = 1'b1;
                updates_flags = 1'b1;
                alu_op        = `ALU_OR;
            end

            `OP_XOR: begin
                is_alu_wb     = 1'b1;
                updates_flags = 1'b1;
                alu_op        = `ALU_XOR;
            end

            `OP_NOT: begin
                is_alu_wb     = 1'b1;
                updates_flags = 1'b1;
                alu_op        = `ALU_NOT;
            end

            `OP_CMP: begin
                is_cmp        = 1'b1;
                updates_flags = 1'b1;
                alu_op        = `ALU_CMP;
            end

            `OP_LD: begin
                is_ld = 1'b1;
            end

            `OP_ST: begin
                is_st = 1'b1;
            end

            `OP_JMP: begin
                is_jmp = 1'b1;
            end

            `OP_JZ: begin
                is_jz = 1'b1;
            end

            `OP_JNZ: begin
                is_jnz = 1'b1;
            end

            `OP_HALT: begin
                is_halt = 1'b1;
            end

            default: begin
                is_nop = 1'b1;
            end
        endcase
    end

endmodule

`default_nettype wire
