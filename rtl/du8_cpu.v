// ============================================================================
// Archivo      : rtl/du8_cpu.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Módulo       : du8_cpu
// Descripción  : Núcleo completo de la CPU DU8 de 8 bits (arquitectura Harvard
//                sin pipeline). Integra PC, IR, instruction_decoder,
//                control_unit (FSM 6 estados), register_bank (R0-R7 + ACC),
//                ALU de 8 bits, FLAGS (Z, C, N), MAR y MDR.
//                Código 100% sintetizable para Yosys / OpenLane 2 (sky130_fd_sc_hd).
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

`include "du8_defs.vh"

module du8_cpu (
    input  wire        clk,         // Reloj del sistema (1 MHz nominal)
    input  wire        rst_n,       // Reset sincronizado activo en bajo
    // Bus de instrucciones (Harvard - hacia ROM)
    output wire [7:0]  rom_addr,    // Dirección de instrucción (PC)
    input  wire [15:0] rom_data,    // Palabra de instrucción de 16 bits
    // Bus de datos (hacia RAM y periféricos MMIO)
    output wire [7:0]  data_addr,   // Dirección de datos (MAR)
    output wire [7:0]  data_wdata,  // Dato a escribir (MDR)
    input  wire [7:0]  data_rdata,  // Dato leído desde RAM/periféricos
    output wire        data_we,     // Habilitación de escritura en bus de datos
    output wire        data_re,     // Habilitación de lectura en bus de datos
    // Estado
    output wire        halted       // 1 cuando la CPU ha ejecutado HALT
);

    // ------------------------------------------------------------------------
    // Registros internos especiales de la CPU
    // ------------------------------------------------------------------------
    reg [15:0] ir;
    reg        flag_z_reg;
    reg        flag_c_reg;
    reg        flag_n_reg;
    reg [7:0]  mar;
    reg [7:0]  mdr;

    // ------------------------------------------------------------------------
    // Señales de interconexión interna
    // ------------------------------------------------------------------------
    wire [3:0]  opcode;
    wire [3:0]  rd;
    wire [3:0]  rs;
    wire [7:0]  imm8;
    wire [3:0]  alu_op;
    wire        is_nop, is_ldi, is_mov, is_alu_wb, is_cmp;
    wire        is_ld, is_st, is_jmp, is_jz, is_jnz, is_halt;
    wire        updates_flags;

    wire [2:0]  fsm_state;
    wire        ir_we;
    wire        reg_we;
    wire [1:0]  wb_sel;
    wire        flags_we;
    wire        mar_we;
    wire        mdr_we;
    wire        mdr_from_mem;
    wire        pc_inc;
    wire        pc_load;

    wire [3:0]  ra_addr;
    wire [7:0]  ra_data;
    wire [7:0]  rb_data;
    wire [7:0]  wb_data;

    wire [7:0]  alu_result;
    wire        alu_z;
    wire        alu_c;
    wire        alu_n;

    // ------------------------------------------------------------------------
    // 1. Contador de programa (PC)
    // ------------------------------------------------------------------------
    program_counter u_pc (
        .clk         (clk),
        .rst_n       (rst_n),
        .pc_inc      (pc_inc),
        .pc_load     (pc_load),
        .pc_load_val (imm8),
        .pc          (rom_addr)
    );

    // ------------------------------------------------------------------------
    // 2. Registro de instrucción (IR)
    // ------------------------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ir <= 16'h0000;
        end else if (ir_we) begin
            ir <= rom_data;
        end
    end

    // ------------------------------------------------------------------------
    // 3. Decodificador de instrucciones
    // ------------------------------------------------------------------------
    instruction_decoder u_dec (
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

    // ------------------------------------------------------------------------
    // 4. Unidad de control (FSM de 6 estados)
    // ------------------------------------------------------------------------
    control_unit u_ctrl (
        .clk           (clk),
        .rst_n         (rst_n),
        .is_ldi        (is_ldi),
        .is_mov        (is_mov),
        .is_alu_wb     (is_alu_wb),
        .is_ld         (is_ld),
        .is_st         (is_st),
        .is_jmp        (is_jmp),
        .is_jz         (is_jz),
        .is_jnz        (is_jnz),
        .is_halt       (is_halt),
        .updates_flags (updates_flags),
        .flag_z_reg    (flag_z_reg),
        .state         (fsm_state),
        .ir_we         (ir_we),
        .reg_we        (reg_we),
        .wb_sel        (wb_sel),
        .flags_we      (flags_we),
        .mar_we        (mar_we),
        .mdr_we        (mdr_we),
        .mdr_from_mem  (mdr_from_mem),
        .data_re       (data_re),
        .data_we       (data_we),
        .pc_inc        (pc_inc),
        .pc_load       (pc_load),
        .halted        (halted)
    );

    // ------------------------------------------------------------------------
    // 5. Banco de registros (R0-R7 + ACC) y multiplexor Write-Back
    // ------------------------------------------------------------------------
    // En MOV Rd, Rs el puerto A lee Rs para pasar por ALU_PASS hacia Rd.
    // En el resto (incluyendo ST Rs, addr8 donde Rs está en [11:8]), lee rd.
    assign ra_addr = is_mov ? rs : rd;

    assign wb_data = (wb_sel == 2'd1) ? imm8 :
                     (wb_sel == 2'd2) ? data_rdata :
                                        alu_result;

    register_bank u_regs (
        .clk     (clk),
        .rst_n   (rst_n),
        .we      (reg_we),
        .waddr   (rd),
        .wdata   (wb_data),
        .ra_addr (ra_addr),
        .rb_addr (rs),
        .ra_data (ra_data),
        .rb_data (rb_data)
    );

    // ------------------------------------------------------------------------
    // 6. Unidad Aritmético-Lógica (ALU) y Registro de Banderas (FLAGS)
    // ------------------------------------------------------------------------
    alu u_alu (
        .rst_n  (rst_n),
        .a      (ra_data),
        .b      (rb_data),
        .alu_op (alu_op),
        .result (alu_result),
        .flag_z (alu_z),
        .flag_c (alu_c),
        .flag_n (alu_n)
    );

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            flag_z_reg <= 1'b0;
            flag_c_reg <= 1'b0;
            flag_n_reg <= 1'b0;
        end else if (flags_we) begin
            flag_z_reg <= alu_z;
            flag_c_reg <= alu_c;
            flag_n_reg <= alu_n;
        end
    end

    // ------------------------------------------------------------------------
    // 7. Registros de dirección y datos de memoria (MAR y MDR)
    // ------------------------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mar <= 8'h00;
        end else if (mar_we) begin
            mar <= imm8;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mdr <= 8'h00;
        end else if (mdr_we) begin
            mdr <= mdr_from_mem ? data_rdata : ra_data;
        end
    end

    assign data_addr  = mar;
    assign data_wdata = mdr;

endmodule

`default_nettype wire
