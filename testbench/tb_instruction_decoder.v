// ============================================================================
// Archivo      : testbench/tb_instruction_decoder.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Descripción  : Testbench auto-verificable para rtl/instruction_decoder.v.
//                Valida la decodificación de los 16 opcodes (0h-Fh), extracción
//                de rd, rs, imm8, alu_op y banderas de tipo sin ambigüedades.
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

`include "du8_defs.vh"

module tb_instruction_decoder;

    reg  [15:0] ir;
    wire [3:0]  opcode;
    wire [3:0]  rd;
    wire [3:0]  rs;
    wire [7:0]  imm8;
    wire [3:0]  alu_op;
    wire        is_nop, is_ldi, is_mov, is_alu_wb, is_cmp;
    wire        is_ld, is_st, is_jmp, is_jz, is_jnz, is_halt;
    wire        updates_flags;

    integer test_count;
    integer error_count;

    instruction_decoder dut (
        .ir            (ir),
        .opcode        (opcode),
        .rd            (rd),
        .rs            (rs),
        .imm8          (imm8),
        .alu_op        (alu_op),
        .is_nop        (is_nop),
        .is_ldi        (is_ldi),
        .is_mov        (is_mov),
        .is_alu_wb     (is_alu_wb),
        .is_cmp        (is_cmp),
        .is_ld         (is_ld),
        .is_st         (is_st),
        .is_jmp        (is_jmp),
        .is_jz         (is_jz),
        .is_jnz        (is_jnz),
        .is_halt       (is_halt),
        .updates_flags (updates_flags)
    );

    wire [10:0] type_vec = {is_halt, is_jnz, is_jz, is_jmp, is_st, is_ld,
                            is_cmp, is_alu_wb, is_mov, is_ldi, is_nop};

    task check_dec;
        input [15:0]     t_ir;
        input [3:0]      exp_rd;
        input [3:0]      exp_rs;
        input [7:0]      exp_imm8;
        input [3:0]      exp_alu_op;
        input [10:0]     exp_type;
        input            exp_flags;
        input [8*24-1:0] desc;
        begin
            ir = t_ir;
            #10;
            test_count = test_count + 1;
            if ((opcode !== t_ir[15:12]) ||
                (rd !== exp_rd)          ||
                (rs !== exp_rs)          ||
                (imm8 !== exp_imm8)      ||
                (alu_op !== exp_alu_op)  ||
                (type_vec !== exp_type)  ||
                (updates_flags !== exp_flags)) begin
                error_count = error_count + 1;
                $display("[FAIL] %0s | ir=0x%04h", desc, t_ir);
                $display("       esp: rd=%h rs=%h imm=%02h alu=%0d type=%011b flg=%b",
                         exp_rd, exp_rs, exp_imm8, exp_alu_op, exp_type, exp_flags);
                $display("       obt: rd=%h rs=%h imm=%02h alu=%0d type=%011b flg=%b",
                         rd, rs, imm8, alu_op, type_vec, updates_flags);
            end
        end
    endtask

    initial begin
        $dumpfile("tb_instruction_decoder.vcd");
        $dumpvars(0, tb_instruction_decoder);

        test_count  = 0;
        error_count = 0;

        $display("============================================================");
        $display(" Iniciando simulacion: tb_instruction_decoder (Etapa 4.1)");
        $display("============================================================");

        // type_vec = {halt, jnz, jz, jmp, st, ld, cmp, alu_wb, mov, ldi, nop}
        check_dec(16'h0000, 4'h0, 4'h0, 8'h00, `ALU_PASS, 11'b00000000001, 1'b0, "NOP");
        check_dec(16'h100A, 4'h0, 4'h0, 8'h0A, `ALU_PASS, 11'b00000000010, 1'b0, "LDI R0, 10");
        check_dec(16'h2800, 4'h8, 4'h0, 8'h00, `ALU_PASS, 11'b00000000100, 1'b0, "MOV ACC, R0");
        check_dec(16'h3010, 4'h0, 4'h1, 8'h10, `ALU_ADD,  11'b00000001000, 1'b1, "ADD R0, R1");
        check_dec(16'h4230, 4'h2, 4'h3, 8'h30, `ALU_SUB,  11'b00000001000, 1'b1, "SUB R2, R3");
        check_dec(16'h5450, 4'h4, 4'h5, 8'h50, `ALU_AND,  11'b00000001000, 1'b1, "AND R4, R5");
        check_dec(16'h6670, 4'h6, 4'h7, 8'h70, `ALU_OR,   11'b00000001000, 1'b1, "OR  R6, R7");
        check_dec(16'h7780, 4'h7, 4'h8, 8'h80, `ALU_XOR,  11'b00000001000, 1'b1, "XOR R7, ACC");
        check_dec(16'h8300, 4'h3, 4'h0, 8'h00, `ALU_NOT,  11'b00000001000, 1'b1, "NOT R3");
        check_dec(16'h9120, 4'h1, 4'h2, 8'h20, `ALU_CMP,  11'b00000010000, 1'b1, "CMP R1, R2");
        check_dec(16'hA5F2, 4'h5, 4'hF, 8'hF2, `ALU_PASS, 11'b00000100000, 1'b0, "LD  R5, F2h");
        check_dec(16'hB8F1, 4'h8, 4'hF, 8'hF1, `ALU_PASS, 11'b00001000000, 1'b0, "ST  ACC, F1h");
        check_dec(16'hC042, 4'h0, 4'h4, 8'h42, `ALU_PASS, 11'b00010000000, 1'b0, "JMP 42h");
        check_dec(16'hD010, 4'h0, 4'h1, 8'h10, `ALU_PASS, 11'b00100000000, 1'b0, "JZ  10h");
        check_dec(16'hE0FF, 4'h0, 4'hF, 8'hFF, `ALU_PASS, 11'b01000000000, 1'b0, "JNZ FFh");
        check_dec(16'hF000, 4'h0, 4'h0, 8'h00, `ALU_PASS, 11'b10000000000, 1'b0, "HALT");

        $display("============================================================");
        $display(" Pruebas ejecutadas : %0d", test_count);
        $display(" Errores detectados : %0d", error_count);
        if (error_count == 0) begin
            $display(" RESULTADO          : PASS (instruction_decoder OK)");
        end else begin
            $display(" RESULTADO          : FAIL");
        end
        $display("============================================================");

        $finish;
    end

endmodule

`default_nettype wire
