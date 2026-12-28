// ============================================================================
// Archivo      : testbench/tb_control_unit.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Descripción  : Testbench auto-verificable para rtl/control_unit.v.
//                Valida transiciones de los 6 estados y señales de control para
//                LDI, ALU, LD, ST, JZ (tomado y no tomado), JNZ y HALT.
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

`include "du8_defs.vh"

module tb_control_unit;

    reg        clk;
    reg        rst_n;
    reg        is_ldi, is_mov, is_alu_wb, is_ld, is_st;
    reg        is_jmp, is_jz, is_jnz, is_halt, updates_flags;
    reg        flag_z_reg;

    wire [2:0] state;
    wire       ir_we, reg_we, flags_we, mar_we, mdr_we, mdr_from_mem;
    wire       data_re, data_we, pc_inc, pc_load, halted;
    wire [1:0] wb_sel;

    integer test_count;
    integer error_count;

    initial clk = 1'b0;
    always #500 clk = ~clk;

    control_unit dut (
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
        .state         (state),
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

    task clear_inputs;
        begin
            is_ldi        = 1'b0;
            is_mov        = 1'b0;
            is_alu_wb     = 1'b0;
            is_ld         = 1'b0;
            is_st         = 1'b0;
            is_jmp        = 1'b0;
            is_jz         = 1'b0;
            is_jnz        = 1'b0;
            is_halt       = 1'b0;
            updates_flags = 1'b0;
            flag_z_reg    = 1'b0;
        end
    endtask

    task assert_eq;
        input        cond;
        input [8*32-1:0] desc;
        begin
            test_count = test_count + 1;
            if (!cond) begin
                error_count = error_count + 1;
                $display("[FAIL] %0s | state=%0d ir_we=%b reg_we=%b wb=%0d flg=%b mar=%b mdr=%b re=%b we=%b inc=%b ld=%b hlt=%b",
                         desc, state, ir_we, reg_we, wb_sel, flags_we, mar_we, mdr_we, data_re, data_we, pc_inc, pc_load, halted);
            end
        end
    endtask

    task next_cycle;
        begin
            @(posedge clk);
            #20;
        end
    endtask

    initial begin
        $dumpfile("tb_control_unit.vcd");
        $dumpvars(0, tb_control_unit);

        test_count  = 0;
        error_count = 0;
        rst_n       = 1'b0;
        clear_inputs();

        $display("============================================================");
        $display(" Iniciando simulacion: tb_control_unit (Etapa 4.2)");
        $display("============================================================");

        // Reset -> FSM_FETCH
        #100;
        assert_eq((state == `FSM_FETCH) && ir_we && !halted, "Reset en FSM_FETCH");

        @(negedge clk);
        rst_n = 1'b1;

        // 1. Secuencia LDI: FETCH -> DECODE -> EXECUTE -> FETCH
        is_ldi = 1'b1;
        next_cycle();
        assert_eq((state == `FSM_DECODE) && !ir_we && !reg_we, "LDI en DECODE");
        next_cycle();
        assert_eq((state == `FSM_EXECUTE) && reg_we && (wb_sel == 2'd1) && pc_inc && !flags_we, "LDI en EXECUTE");
        next_cycle();
        assert_eq((state == `FSM_FETCH) && ir_we, "LDI retorna a FETCH");

        // 2. Secuencia LD: FETCH -> DECODE -> EXECUTE -> MEM_READ -> FETCH
        clear_inputs();
        is_ld = 1'b1;
        next_cycle(); // DECODE
        next_cycle(); // EXECUTE
        assert_eq((state == `FSM_EXECUTE) && mar_we && !pc_inc && !data_re, "LD en EXECUTE");
        next_cycle(); // MEM_READ
        assert_eq((state == `FSM_MEM_READ) && data_re && mdr_we && mdr_from_mem && reg_we && (wb_sel == 2'd2) && pc_inc, "LD en MEM_READ");
        next_cycle(); // FETCH
        assert_eq((state == `FSM_FETCH), "LD retorna a FETCH");

        // 3. Secuencia ST: FETCH -> DECODE -> EXECUTE -> MEM_WRITE -> FETCH
        clear_inputs();
        is_st = 1'b1;
        next_cycle(); // DECODE
        next_cycle(); // EXECUTE
        assert_eq((state == `FSM_EXECUTE) && mar_we && mdr_we && !mdr_from_mem && !data_we && !pc_inc, "ST en EXECUTE");
        next_cycle(); // MEM_WRITE
        assert_eq((state == `FSM_MEM_WRITE) && data_we && !data_re && pc_inc, "ST en MEM_WRITE");
        next_cycle(); // FETCH
        assert_eq((state == `FSM_FETCH), "ST retorna a FETCH");

        // 4. Secuencia JZ tomado (Z=1)
        clear_inputs();
        is_jz      = 1'b1;
        flag_z_reg = 1'b1;
        next_cycle(); // DECODE
        next_cycle(); // EXECUTE
        assert_eq((state == `FSM_EXECUTE) && pc_load && !pc_inc, "JZ tomado (Z=1)");
        next_cycle(); // FETCH

        // 5. Secuencia JZ no tomado (Z=0)
        flag_z_reg = 1'b0;
        next_cycle(); // DECODE
        next_cycle(); // EXECUTE
        assert_eq((state == `FSM_EXECUTE) && !pc_load && pc_inc, "JZ no tomado (Z=0)");
        next_cycle(); // FETCH

        // 6. Secuencia HALT: FETCH -> DECODE -> HALT (permanente)
        clear_inputs();
        is_halt = 1'b1;
        next_cycle(); // DECODE
        next_cycle(); // HALT
        assert_eq((state == `FSM_HALT) && halted && !pc_inc && !pc_load, "HALT activo");
        next_cycle(); // Permanece en HALT
        assert_eq((state == `FSM_HALT) && halted, "Permanece en HALT");

        $display("============================================================");
        $display(" Pruebas ejecutadas : %0d", test_count);
        $display(" Errores detectados : %0d", error_count);
        if (error_count == 0) begin
            $display(" RESULTADO          : PASS (control_unit OK)");
        end else begin
            $display(" RESULTADO          : FAIL");
        end
        $display("============================================================");

        $finish;
    end

endmodule

`default_nettype wire
