// ============================================================================
// Archivo      : testbench/tb_rst_sync.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Descripción  : Testbench auto-verificable para rtl/rst_sync.v.
//                Valida aserción asíncrona inmediata y liberación síncrona
//                tras exactamente 2 flancos positivos de clk.
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

module tb_rst_sync;

    reg  clk;
    reg  ext_rst_n;
    wire sync_rst_n;

    integer test_count;
    integer error_count;

    initial clk = 1'b0;
    always #500 clk = ~clk;

    rst_sync dut (
        .clk        (clk),
        .ext_rst_n  (ext_rst_n),
        .sync_rst_n (sync_rst_n)
    );

    task check_rst;
        input            exp;
        input [8*32-1:0] desc;
        begin
            test_count = test_count + 1;
            if (sync_rst_n !== exp) begin
                error_count = error_count + 1;
                $display("[FAIL] %0s | esp=%b obt=%b", desc, exp, sync_rst_n);
            end
        end
    endtask

    initial begin
        $dumpfile("tb_rst_sync.vcd");
        $dumpvars(0, tb_rst_sync);

        test_count  = 0;
        error_count = 0;
        ext_rst_n   = 1'b0;

        $display("============================================================");
        $display(" Iniciando simulacion: tb_rst_sync (DU8-SKY130 - Etapa 3.5)");
        $display("============================================================");

        // 1. Aserción inicial
        #50;
        check_rst(1'b0, "Reset activo inicial");

        // 2. Liberación asíncrona de ext_rst_n entre flancos
        #123;
        ext_rst_n = 1'b1;
        #20;
        check_rst(1'b0, "Aun en 0 antes del 1er flanco");

        // 1er flanco positivo -> sync_ff = 2'b01, salida aun 0
        @(posedge clk);
        #20;
        check_rst(1'b0, "Aun en 0 tras 1er flanco");

        // 2do flanco positivo -> sync_ff = 2'b11, salida se libera a 1
        @(posedge clk);
        #20;
        check_rst(1'b1, "Liberado a 1 tras 2do flanco");

        // 3. Aserción asíncrona inmediata entre flancos
        #237;
        ext_rst_n = 1'b0;
        #10;
        check_rst(1'b0, "Asercion asincrona inmediata");

        $display("============================================================");
        $display(" Pruebas ejecutadas : %0d", test_count);
        $display(" Errores detectados : %0d", error_count);
        if (error_count == 0) begin
            $display(" RESULTADO          : PASS (rst_sync OK)");
        end else begin
            $display(" RESULTADO          : FAIL");
        end
        $display("============================================================");

        $finish;
    end

endmodule

`default_nettype wire
