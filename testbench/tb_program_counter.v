// ============================================================================
// Archivo      : testbench/tb_program_counter.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Descripción  : Testbench auto-verificable para rtl/program_counter.v.
//                Valida reset, incremento, retención, carga de salto, prioridad
//                pc_load sobre pc_inc, desbordamiento FFh -> 00h y reset activo.
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

module tb_program_counter;

    reg        clk;
    reg        rst_n;
    reg        pc_inc;
    reg        pc_load;
    reg  [7:0] pc_load_val;
    wire [7:0] pc;

    integer test_count;
    integer error_count;

    initial clk = 1'b0;
    always #500 clk = ~clk;

    program_counter dut (
        .clk         (clk),
        .rst_n       (rst_n),
        .pc_inc      (pc_inc),
        .pc_load     (pc_load),
        .pc_load_val (pc_load_val),
        .pc          (pc)
    );

    task check_pc;
        input [7:0]      exp_pc;
        input [8*32-1:0] desc;
        begin
            test_count = test_count + 1;
            if (pc !== exp_pc) begin
                error_count = error_count + 1;
                $display("[FAIL] %0s | esp=0x%02h obt=0x%02h", desc, exp_pc, pc);
            end
        end
    endtask

    task step_clk;
        input       t_inc;
        input       t_load;
        input [7:0] t_val;
        begin
            @(negedge clk);
            pc_inc      = t_inc;
            pc_load     = t_load;
            pc_load_val = t_val;
            @(posedge clk);
            #10;
        end
    endtask

    initial begin
        $dumpfile("tb_program_counter.vcd");
        $dumpvars(0, tb_program_counter);

        test_count  = 0;
        error_count = 0;
        rst_n       = 1'b0;
        pc_inc      = 1'b0;
        pc_load     = 1'b0;
        pc_load_val = 8'h00;

        $display("============================================================");
        $display(" Iniciando simulacion: tb_program_counter (DU8-SKY130 E3.2)");
        $display("============================================================");

        // 1. Reset inicial
        #100;
        check_pc(8'h00, "Reset inicial PC=00h");

        // Liberar reset
        @(negedge clk);
        rst_n = 1'b1;

        // 2. Incrementos consecutivos
        step_clk(1'b1, 1'b0, 8'h00); check_pc(8'h01, "Incremento 00->01");
        step_clk(1'b1, 1'b0, 8'h00); check_pc(8'h02, "Incremento 01->02");
        step_clk(1'b1, 1'b0, 8'h00); check_pc(8'h03, "Incremento 02->03");

        // 3. Retención (HALT / sin control)
        step_clk(1'b0, 1'b0, 8'hAA); check_pc(8'h03, "Retencion PC=03h");
        step_clk(1'b0, 1'b0, 8'h55); check_pc(8'h03, "Retencion sostenida PC=03h");

        // 4. Carga directa (JMP)
        step_clk(1'b0, 1'b1, 8'hFE); check_pc(8'hFE, "Carga PC=FEh");

        // 5. Desbordamiento controlado FFh -> 00h
        step_clk(1'b1, 1'b0, 8'h00); check_pc(8'hFF, "Incremento FE->FF");
        step_clk(1'b1, 1'b0, 8'h00); check_pc(8'h00, "Wrap FF->00");

        // 6. Prioridad pc_load sobre pc_inc cuando ambos son 1
        step_clk(1'b1, 1'b1, 8'h42); check_pc(8'h42, "Prioridad pc_load sobre pc_inc");

        // 7. Reset asíncrono
        #125;
        rst_n = 1'b0;
        #20;
        check_pc(8'h00, "Reset asincrono -> 00h");

        $display("============================================================");
        $display(" Pruebas ejecutadas : %0d", test_count);
        $display(" Errores detectados : %0d", error_count);
        if (error_count == 0) begin
            $display(" RESULTADO          : PASS (program_counter OK)");
        end else begin
            $display(" RESULTADO          : FAIL");
        end
        $display("============================================================");

        $finish;
    end

endmodule

`default_nettype wire
