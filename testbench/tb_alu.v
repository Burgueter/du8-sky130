// ============================================================================
// Archivo      : testbench/tb_alu.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Descripción  : Testbench auto-verificable (solo simulación) para rtl/alu.v.
//                Valida reset, las 10 operaciones de la ALU, códigos reservados,
//                casos límite (00h, 7Fh, 80h, FFh) y barrido contra modelo de
//                referencia. Genera tb_alu.vcd para inspección en GTKWave.
// Compilación  : iverilog -g2005 -Wall -I rtl -o tb_alu.vvp rtl/alu.v testbench/tb_alu.v
// Simulación   : vvp tb_alu.vvp
// Ondas        : gtkwave tb_alu.vcd
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

`include "du8_defs.vh"

module tb_alu;

    // Señales de estímulo hacia la ALU
    reg        rst_n;
    reg  [7:0] a;
    reg  [7:0] b;
    reg  [3:0] alu_op;

    // Salidas observadas de la ALU
    wire [7:0] result;
    wire       flag_z;
    wire       flag_c;
    wire       flag_n;

    // Contadores de verificación
    integer test_count;
    integer error_count;

    // Variables auxiliares para barrido contra modelo de referencia
    integer i;
    integer j;
    reg [7:0] vec [0:7];
    reg [8:0] ref_ext;
    reg [7:0] ref_res;

    // Instancia del módulo bajo prueba (DUT)
    alu dut (
        .rst_n  (rst_n),
        .a      (a),
        .b      (b),
        .alu_op (alu_op),
        .result (result),
        .flag_z (flag_z),
        .flag_c (flag_c),
        .flag_n (flag_n)
    );

    // Tarea de verificación dirigida
    task check_alu;
        input              t_rst_n;
        input [3:0]        t_op;
        input [7:0]        t_a;
        input [7:0]        t_b;
        input [7:0]        exp_res;
        input              exp_z;
        input              exp_c;
        input              exp_n;
        input [8*32-1:0]   desc;
        begin
            rst_n  = t_rst_n;
            alu_op = t_op;
            a      = t_a;
            b      = t_b;
            #10; // Tiempo de propagación combinacional para inspección de ondas

            test_count = test_count + 1;
            if ((result !== exp_res) ||
                (flag_z !== exp_z)   ||
                (flag_c !== exp_c)   ||
                (flag_n !== exp_n)) begin
                error_count = error_count + 1;
                $display("[FAIL] %0s | rst_n=%b op=%0d a=0x%02h b=0x%02h",
                         desc, t_rst_n, t_op, t_a, t_b);
                $display("       Esperado : res=0x%02h Z=%b C=%b N=%b",
                         exp_res, exp_z, exp_c, exp_n);
                $display("       Obtenido : res=0x%02h Z=%b C=%b N=%b",
                         result, flag_z, flag_c, flag_n);
            end
        end
    endtask

    initial begin
        // Volcado de señales para GTKWave
        $dumpfile("tb_alu.vcd");
        $dumpvars(0, tb_alu);

        test_count  = 0;
        error_count = 0;

        $display("============================================================");
        $display(" Iniciando simulacion: tb_alu (DU8-SKY130 - Etapa 2)");
        $display("============================================================");

        // --------------------------------------------------------------------
        // 1. Pruebas de reset (rst_n = 0)
        // --------------------------------------------------------------------
        check_alu(1'b0, `ALU_ADD,  8'hFF, 8'hFF, 8'h00, 1'b0, 1'b0, 1'b0, "RST_N=0 durante ADD FF+FF");
        check_alu(1'b0, `ALU_NOT,  8'h00, 8'h00, 8'h00, 1'b0, 1'b0, 1'b0, "RST_N=0 durante NOT 00");
        check_alu(1'b0, `ALU_PASS, 8'hA5, 8'h5A, 8'h00, 1'b0, 1'b0, 1'b0, "RST_N=0 durante PASS A5");

        // --------------------------------------------------------------------
        // 2. ADD (Suma de 8 bits)
        // --------------------------------------------------------------------
        check_alu(1'b1, `ALU_ADD,  8'd10, 8'd20, 8'd30, 1'b0, 1'b0, 1'b0, "ADD 10 + 20 = 30 (prog prueba)");
        check_alu(1'b1, `ALU_ADD,  8'h00, 8'h00, 8'h00, 1'b1, 1'b0, 1'b0, "ADD 00 + 00 = 00 (Z=1)");
        check_alu(1'b1, `ALU_ADD,  8'h7F, 8'h01, 8'h80, 1'b0, 1'b0, 1'b1, "ADD 7F + 01 = 80 (N=1)");
        check_alu(1'b1, `ALU_ADD,  8'hFF, 8'h01, 8'h00, 1'b1, 1'b1, 1'b0, "ADD FF + 01 = 00 (Z=1, C=1)");
        check_alu(1'b1, `ALU_ADD,  8'hFF, 8'hFF, 8'hFE, 1'b0, 1'b1, 1'b1, "ADD FF + FF = FE (C=1, N=1)");

        // --------------------------------------------------------------------
        // 3. SUB (Resta de 8 bits, C = borrow)
        // --------------------------------------------------------------------
        check_alu(1'b1, `ALU_SUB,  8'd20, 8'd10, 8'd10, 1'b0, 1'b0, 1'b0, "SUB 20 - 10 = 10");
        check_alu(1'b1, `ALU_SUB,  8'h55, 8'h55, 8'h00, 1'b1, 1'b0, 1'b0, "SUB 55 - 55 = 00 (Z=1)");
        check_alu(1'b1, `ALU_SUB,  8'd10, 8'd20, 8'hF6, 1'b0, 1'b1, 1'b1, "SUB 10 - 20 = F6 (C=1, N=1)");
        check_alu(1'b1, `ALU_SUB,  8'h00, 8'h01, 8'hFF, 1'b0, 1'b1, 1'b1, "SUB 00 - 01 = FF (C=1, N=1)");
        check_alu(1'b1, `ALU_SUB,  8'h00, 8'hFF, 8'h01, 1'b0, 1'b1, 1'b0, "SUB 00 - FF = 01 (C=1, N=0)");

        // --------------------------------------------------------------------
        // 4. AND, OR, XOR, NOT
        // --------------------------------------------------------------------
        check_alu(1'b1, `ALU_AND,  8'hA5, 8'h0F, 8'h05, 1'b0, 1'b0, 1'b0, "AND A5 & 0F = 05");
        check_alu(1'b1, `ALU_AND,  8'hAA, 8'h55, 8'h00, 1'b1, 1'b0, 1'b0, "AND AA & 55 = 00 (Z=1)");
        check_alu(1'b1, `ALU_AND,  8'hFF, 8'h80, 8'h80, 1'b0, 1'b0, 1'b1, "AND FF & 80 = 80 (N=1)");

        check_alu(1'b1, `ALU_OR,   8'hA0, 8'h05, 8'hA5, 1'b0, 1'b0, 1'b1, "OR  A0 | 05 = A5 (N=1)");
        check_alu(1'b1, `ALU_OR,   8'h00, 8'h00, 8'h00, 1'b1, 1'b0, 1'b0, "OR  00 | 00 = 00 (Z=1)");
        check_alu(1'b1, `ALU_OR,   8'hAA, 8'h55, 8'hFF, 1'b0, 1'b0, 1'b1, "OR  AA | 55 = FF (N=1)");

        check_alu(1'b1, `ALU_XOR,  8'hA5, 8'hFF, 8'h5A, 1'b0, 1'b0, 1'b0, "XOR A5 ^ FF = 5A");
        check_alu(1'b1, `ALU_XOR,  8'h3C, 8'h3C, 8'h00, 1'b1, 1'b0, 1'b0, "XOR 3C ^ 3C = 00 (Z=1)");
        check_alu(1'b1, `ALU_XOR,  8'h80, 8'h00, 8'h80, 1'b0, 1'b0, 1'b1, "XOR 80 ^ 00 = 80 (N=1)");

        check_alu(1'b1, `ALU_NOT,  8'h00, 8'hAA, 8'hFF, 1'b0, 1'b0, 1'b1, "NOT 00 = FF (N=1, ignora b)");
        check_alu(1'b1, `ALU_NOT,  8'hFF, 8'h55, 8'h00, 1'b1, 1'b0, 1'b0, "NOT FF = 00 (Z=1, ignora b)");
        check_alu(1'b1, `ALU_NOT,  8'hA5, 8'h00, 8'h5A, 1'b0, 1'b0, 1'b0, "NOT A5 = 5A");

        // --------------------------------------------------------------------
        // 5. INC y DEC
        // --------------------------------------------------------------------
        check_alu(1'b1, `ALU_INC,  8'h00, 8'hFF, 8'h01, 1'b0, 1'b0, 1'b0, "INC 00 = 01");
        check_alu(1'b1, `ALU_INC,  8'h7F, 8'h00, 8'h80, 1'b0, 1'b0, 1'b1, "INC 7F = 80 (N=1)");
        check_alu(1'b1, `ALU_INC,  8'hFF, 8'h00, 8'h00, 1'b1, 1'b1, 1'b0, "INC FF = 00 (Z=1, C=1)");

        check_alu(1'b1, `ALU_DEC,  8'h02, 8'hFF, 8'h01, 1'b0, 1'b0, 1'b0, "DEC 02 = 01");
        check_alu(1'b1, `ALU_DEC,  8'h01, 8'h00, 8'h00, 1'b1, 1'b0, 1'b0, "DEC 01 = 00 (Z=1)");
        check_alu(1'b1, `ALU_DEC,  8'h00, 8'h00, 8'hFF, 1'b0, 1'b1, 1'b1, "DEC 00 = FF (C=1, N=1)");
        check_alu(1'b1, `ALU_DEC,  8'h80, 8'h00, 8'h7F, 1'b0, 1'b0, 1'b0, "DEC 80 = 7F (N=0)");

        // --------------------------------------------------------------------
        // 6. CMP (Comparacion: a - b, C = borrow)
        // --------------------------------------------------------------------
        check_alu(1'b1, `ALU_CMP,  8'h2A, 8'h2A, 8'h00, 1'b1, 1'b0, 1'b0, "CMP 2A == 2A (Z=1, C=0)");
        check_alu(1'b1, `ALU_CMP,  8'h30, 8'h10, 8'h20, 1'b0, 1'b0, 1'b0, "CMP 30 > 10 (Z=0, C=0)");
        check_alu(1'b1, `ALU_CMP,  8'h10, 8'h30, 8'hE0, 1'b0, 1'b1, 1'b1, "CMP 10 < 30 (Z=0, C=1, N=1)");
        check_alu(1'b1, `ALU_CMP,  8'h00, 8'hFF, 8'h01, 1'b0, 1'b1, 1'b0, "CMP 00 < FF (Z=0, C=1, N=0)");

        // --------------------------------------------------------------------
        // 7. PASS (Pasa operando A sin modificar)
        // --------------------------------------------------------------------
        check_alu(1'b1, `ALU_PASS, 8'h00, 8'hFF, 8'h00, 1'b1, 1'b0, 1'b0, "PASS 00 (Z=1)");
        check_alu(1'b1, `ALU_PASS, 8'h1E, 8'hAA, 8'h1E, 1'b0, 1'b0, 1'b0, "PASS 1E (ignora b)");
        check_alu(1'b1, `ALU_PASS, 8'h81, 8'h00, 8'h81, 1'b0, 1'b0, 1'b1, "PASS 81 (N=1)");

        // --------------------------------------------------------------------
        // 8. Opcodes reservados de ALU (10..15)
        // --------------------------------------------------------------------
        check_alu(1'b1, 4'd10,     8'hFF, 8'hFF, 8'h00, 1'b1, 1'b0, 1'b0, "OP reservado 10 -> 00");
        check_alu(1'b1, 4'd15,     8'hA5, 8'h5A, 8'h00, 1'b1, 1'b0, 1'b0, "OP reservado 15 -> 00");

        // --------------------------------------------------------------------
        // 9. Barrido sistemático de vectores críticos en las 10 operaciones
        // --------------------------------------------------------------------
        vec[0] = 8'h00;
        vec[1] = 8'h01;
        vec[2] = 8'h55;
        vec[3] = 8'h7F;
        vec[4] = 8'h80;
        vec[5] = 8'hAA;
        vec[6] = 8'hFE;
        vec[7] = 8'hFF;

        for (i = 0; i < 8; i = i + 1) begin
            for (j = 0; j < 8; j = j + 1) begin
                // ADD
                ref_ext = {1'b0, vec[i]} + {1'b0, vec[j]};
                check_alu(1'b1, `ALU_ADD, vec[i], vec[j],
                          ref_ext[7:0], (ref_ext[7:0] == 8'h00), ref_ext[8], ref_ext[7],
                          "SWEEP ADD");
                // SUB
                ref_ext = {1'b0, vec[i]} - {1'b0, vec[j]};
                check_alu(1'b1, `ALU_SUB, vec[i], vec[j],
                          ref_ext[7:0], (ref_ext[7:0] == 8'h00), ref_ext[8], ref_ext[7],
                          "SWEEP SUB");
                // AND
                ref_res = vec[i] & vec[j];
                check_alu(1'b1, `ALU_AND, vec[i], vec[j],
                          ref_res, (ref_res == 8'h00), 1'b0, ref_res[7],
                          "SWEEP AND");
                // OR
                ref_res = vec[i] | vec[j];
                check_alu(1'b1, `ALU_OR, vec[i], vec[j],
                          ref_res, (ref_res == 8'h00), 1'b0, ref_res[7],
                          "SWEEP OR");
                // XOR
                ref_res = vec[i] ^ vec[j];
                check_alu(1'b1, `ALU_XOR, vec[i], vec[j],
                          ref_res, (ref_res == 8'h00), 1'b0, ref_res[7],
                          "SWEEP XOR");
                // CMP
                ref_ext = {1'b0, vec[i]} - {1'b0, vec[j]};
                check_alu(1'b1, `ALU_CMP, vec[i], vec[j],
                          ref_ext[7:0], (ref_ext[7:0] == 8'h00), ref_ext[8], ref_ext[7],
                          "SWEEP CMP");
            end

            // Operaciones unarias sobre vec[i]
            ref_res = ~vec[i];
            check_alu(1'b1, `ALU_NOT, vec[i], 8'h5A,
                      ref_res, (ref_res == 8'h00), 1'b0, ref_res[7], "SWEEP NOT");

            ref_ext = {1'b0, vec[i]} + 9'd1;
            check_alu(1'b1, `ALU_INC, vec[i], 8'h5A,
                      ref_ext[7:0], (ref_ext[7:0] == 8'h00), ref_ext[8], ref_ext[7], "SWEEP INC");

            ref_ext = {1'b0, vec[i]} - 9'd1;
            check_alu(1'b1, `ALU_DEC, vec[i], 8'h5A,
                      ref_ext[7:0], (ref_ext[7:0] == 8'h00), ref_ext[8], ref_ext[7], "SWEEP DEC");

            ref_res = vec[i];
            check_alu(1'b1, `ALU_PASS, vec[i], 8'h5A,
                      ref_res, (ref_res == 8'h00), 1'b0, ref_res[7], "SWEEP PASS");
        end

        // --------------------------------------------------------------------
        // Resumen final
        // --------------------------------------------------------------------
        $display("============================================================");
        $display(" Pruebas ejecutadas : %0d", test_count);
        $display(" Errores detectados : %0d", error_count);
        if (error_count == 0) begin
            $display(" RESULTADO          : PASS (Todas las pruebas de ALU OK)");
        end else begin
            $display(" RESULTADO          : FAIL (Revisar errores anteriores)");
        end
        $display("============================================================");

        $finish;
    end

endmodule

`default_nettype wire
