// ============================================================================
// Archivo      : testbench/tb_register_bank.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Descripción  : Testbench auto-verificable para rtl/register_bank.v.
//                Valida reset asíncrono, escritura/lectura independiente en
//                R0-R7 y ACC, doble puerto de lectura simultáneo, control de we,
//                y comportamiento seguro en direcciones reservadas (9h-Fh).
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

`include "du8_defs.vh"

module tb_register_bank;

    reg        clk;
    reg        rst_n;
    reg        we;
    reg  [3:0] waddr;
    reg  [7:0] wdata;
    reg  [3:0] ra_addr;
    reg  [3:0] rb_addr;

    wire [7:0] ra_data;
    wire [7:0] rb_data;

    integer test_count;
    integer error_count;
    integer k;

    // Reloj de 1 MHz (periodo = 1000 ns)
    initial clk = 1'b0;
    always #500 clk = ~clk;

    register_bank dut (
        .clk     (clk),
        .rst_n   (rst_n),
        .we      (we),
        .waddr   (waddr),
        .wdata   (wdata),
        .ra_addr (ra_addr),
        .rb_addr (rb_addr),
        .ra_data (ra_data),
        .rb_data (rb_data)
    );

    task check_reads;
        input [3:0]      t_ra;
        input [3:0]      t_rb;
        input [7:0]      exp_a;
        input [7:0]      exp_b;
        input [8*32-1:0] desc;
        begin
            ra_addr = t_ra;
            rb_addr = t_rb;
            #20;
            test_count = test_count + 1;
            if ((ra_data !== exp_a) || (rb_data !== exp_b)) begin
                error_count = error_count + 1;
                $display("[FAIL] %0s | ra=%h rb=%h | esp=(%02h,%02h) obt=(%02h,%02h)",
                         desc, t_ra, t_rb, exp_a, exp_b, ra_data, rb_data);
            end
        end
    endtask

    task write_reg;
        input [3:0] t_waddr;
        input [7:0] t_wdata;
        input       t_we;
        begin
            @(negedge clk);
            waddr = t_waddr;
            wdata = t_wdata;
            we    = t_we;
            @(posedge clk);
            #10;
            we = 1'b0;
        end
    endtask

    initial begin
        $dumpfile("tb_register_bank.vcd");
        $dumpvars(0, tb_register_bank);

        test_count  = 0;
        error_count = 0;
        rst_n       = 1'b0;
        we          = 1'b0;
        waddr       = 4'h0;
        wdata       = 8'h00;
        ra_addr     = 4'h0;
        rb_addr     = 4'h0;

        $display("============================================================");
        $display(" Iniciando simulacion: tb_register_bank (DU8-SKY130 - E3.1)");
        $display("============================================================");

        // 1. Verificar estado de reset en los 9 registros y reservados
        #100;
        for (k = 0; k < 16; k = k + 1) begin
            check_reads(k[3:0], k[3:0], 8'h00, 8'h00, "Reset inicial a 00h");
        end

        // Liberar reset
        @(negedge clk);
        rst_n = 1'b1;

        // 2. Escribir valores únicos en R0-R7 y ACC
        write_reg(`REG_R0,  8'h10, 1'b1);
        write_reg(`REG_R1,  8'h21, 1'b1);
        write_reg(`REG_R2,  8'h32, 1'b1);
        write_reg(`REG_R3,  8'h43, 1'b1);
        write_reg(`REG_R4,  8'h54, 1'b1);
        write_reg(`REG_R5,  8'h65, 1'b1);
        write_reg(`REG_R6,  8'h76, 1'b1);
        write_reg(`REG_R7,  8'h87, 1'b1);
        write_reg(`REG_ACC, 8'h98, 1'b1);

        // 3. Verificar aislamiento y lectura simultánea en ambos puertos
        check_reads(`REG_R0,  `REG_R1,  8'h10, 8'h21, "Lectura simultanea R0/R1");
        check_reads(`REG_R2,  `REG_R3,  8'h32, 8'h43, "Lectura simultanea R2/R3");
        check_reads(`REG_R4,  `REG_R5,  8'h54, 8'h65, "Lectura simultanea R4/R5");
        check_reads(`REG_R6,  `REG_R7,  8'h76, 8'h87, "Lectura simultanea R6/R7");
        check_reads(`REG_ACC, `REG_R0,  8'h98, 8'h10, "Lectura simultanea ACC/R0");
        check_reads(`REG_ACC, `REG_ACC, 8'h98, 8'h98, "Lectura mismo reg ACC/ACC");

        // 4. Verificar que we=0 NO sobrescribe
        write_reg(`REG_R0,  8'hFF, 1'b0);
        write_reg(`REG_ACC, 8'hAA, 1'b0);
        check_reads(`REG_R0, `REG_ACC, 8'h10, 8'h98, "Proteccion we=0");

        // 5. Verificar direcciones reservadas (9h-Fh): escritura ignorada, lectura 00h
        for (k = 9; k < 16; k = k + 1) begin
            write_reg(k[3:0], 8'hFF, 1'b1);
            check_reads(k[3:0], `REG_ACC, 8'h00, 8'h98, "Dir reservada 9h-Fh");
        end

        // 6. Verificar reset asíncrono en medio de operación
        #123;
        rst_n = 1'b0;
        #20;
        check_reads(`REG_R0,  `REG_R7,  8'h00, 8'h00, "Reset asincrono R0/R7");
        check_reads(`REG_ACC, `REG_R3,  8'h00, 8'h00, "Reset asincrono ACC/R3");

        $display("============================================================");
        $display(" Pruebas ejecutadas : %0d", test_count);
        $display(" Errores detectados : %0d", error_count);
        if (error_count == 0) begin
            $display(" RESULTADO          : PASS (register_bank OK)");
        end else begin
            $display(" RESULTADO          : FAIL");
        end
        $display("============================================================");

        $finish;
    end

endmodule

`default_nettype wire
