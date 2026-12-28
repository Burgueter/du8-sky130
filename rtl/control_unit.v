// ============================================================================
// Archivo      : rtl/control_unit.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Módulo       : control_unit
// Descripción  : Unidad de control basada en máquina de estados finitos (FSM)
//                de 6 estados sin pipeline (ADR-001 D7):
//                  FETCH -> DECODE -> EXECUTE -> [MEM_READ | MEM_WRITE] -> FETCH
//                  DECODE -> HALT (hasta reset).
//                Genera todas las habilitaciones síncronas del datapath.
//                Código 100% sintetizable para Yosys / OpenLane 2 (sky130_fd_sc_hd).
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

`include "du8_defs.vh"

module control_unit (
    input  wire       clk,            // Reloj del sistema (1 MHz nominal)
    input  wire       rst_n,          // Reset asíncrono activo en bajo
    input  wire       is_ldi,         // Señales decodificadas desde instruction_decoder
    input  wire       is_mov,
    input  wire       is_alu_wb,
    input  wire       is_ld,
    input  wire       is_st,
    input  wire       is_jmp,
    input  wire       is_jz,
    input  wire       is_jnz,
    input  wire       is_halt,
    input  wire       updates_flags,
    input  wire       flag_z_reg,     // Bandera Z registrada en FLAGS
    output reg  [2:0] state,          // Estado actual de la FSM
    output reg        ir_we,          // Capturar rom_data en IR
    output reg        reg_we,         // Escribir en banco de registros
    output reg  [1:0] wb_sel,         // 0: ALU, 1: IMM8, 2: DATA_RDATA
    output reg        flags_we,       // Actualizar registro FLAGS (Z, C, N)
    output reg        mar_we,         // Cargar MAR <= imm8 (addr8)
    output reg        mdr_we,         // Cargar MDR
    output reg        mdr_from_mem,   // 0: MDR <= ra_data (ST), 1: MDR <= data_rdata (LD)
    output reg        data_re,        // Lectura activa en bus de datos
    output reg        data_we,        // Escritura activa en bus de datos
    output reg        pc_inc,         // Incrementar PC + 1
    output reg        pc_load,        // Cargar PC <= imm8 (salto tomado)
    output reg        halted          // 1 cuando la CPU está detenida en HALT
);

    reg [2:0] next_state;
    wire      branch_taken;

    assign branch_taken = is_jmp | (is_jz & flag_z_reg) | (is_jnz & (~flag_z_reg));

    // Registro de estado (secuencial)
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= `FSM_FETCH;
        end else begin
            state <= next_state;
        end
    end

    // Lógica de próximo estado y salidas (combinacional, sin latches)
    always @(*) begin
        next_state   = `FSM_FETCH;
        ir_we        = 1'b0;
        reg_we       = 1'b0;
        wb_sel       = 2'd0;
        flags_we     = 1'b0;
        mar_we       = 1'b0;
        mdr_we       = 1'b0;
        mdr_from_mem = 1'b0;
        data_re      = 1'b0;
        data_we      = 1'b0;
        pc_inc       = 1'b0;
        pc_load      = 1'b0;
        halted       = 1'b0;

        case (state)
            `FSM_FETCH: begin
                ir_we      = 1'b1;
                next_state = `FSM_DECODE;
            end

            `FSM_DECODE: begin
                if (is_halt) begin
                    next_state = `FSM_HALT;
                end else begin
                    next_state = `FSM_EXECUTE;
                end
            end

            `FSM_EXECUTE: begin
                if (is_ld) begin
                    mar_we     = 1'b1;
                    next_state = `FSM_MEM_READ;
                end else if (is_st) begin
                    mar_we       = 1'b1;
                    mdr_we       = 1'b1;
                    mdr_from_mem = 1'b0;
                    next_state   = `FSM_MEM_WRITE;
                end else begin
                    reg_we     = is_ldi | is_mov | is_alu_wb;
                    wb_sel     = is_ldi ? 2'd1 : 2'd0;
                    flags_we   = updates_flags;
                    pc_load    = branch_taken;
                    pc_inc     = ~branch_taken;
                    next_state = `FSM_FETCH;
                end
            end

            `FSM_MEM_READ: begin
                data_re      = 1'b1;
                mdr_we       = 1'b1;
                mdr_from_mem = 1'b1;
                reg_we       = 1'b1;
                wb_sel       = 2'd2;
                pc_inc       = 1'b1;
                next_state   = `FSM_FETCH;
            end

            `FSM_MEM_WRITE: begin
                data_we    = 1'b1;
                pc_inc     = 1'b1;
                next_state = `FSM_FETCH;
            end

            `FSM_HALT: begin
                halted     = 1'b1;
                next_state = `FSM_HALT;
            end

            default: begin
                // Estado de seguridad si ocurre valor ilegal en state
                halted     = 1'b1;
                next_state = `FSM_HALT;
            end
        endcase
    end

endmodule

`default_nettype wire
