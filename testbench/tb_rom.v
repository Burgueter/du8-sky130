// ============================================================================
// Archivo      : testbench/tb_rom.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Descripción  : Testbench auto-verificable para rtl/rom.v.
//                Funciona tanto en modo Mask-ROM sintetizable (sin -DSIMULATION)
//                como en modo $readmemh (con -DSIMULATION), verificando el
//                primer programa de prueba (00h..04h) y HALT (F000h) en 05h..FFh.
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

module tb_rom;

    reg  [7:0]  addr;
    wire [15:0] data;

    integer test_count;
    integer error_count;
    integer k;

    rom #(
        .ROM_FILE("firmware/programs/test01_add.hex")
    ) dut (
        .addr (addr),
        .data (data)
    );

    task check_word;
        input [7:0]      t_addr;
        input [15:0]     exp_word;
        input [8*32-1:0] desc;
        begin
            addr = t_addr;
            #10;
            test_count = test_count + 1;
            if (data !== exp_word) begin
                error_count = error_count + 1;
                $display("[FAIL] %0s | addr=0x%02h | esp=0x%04h obt=0x%04h",
                         desc, t_addr, exp_word, data);
            end
        end
    endtask

    initial begin
        $dumpfile("tb_rom.vcd");
        $dumpvars(0, tb_rom);

        test_count  = 0;
        error_count = 0;
        addr        = 8'h00;

        $display("============================================================");
        $display(" Iniciando simulacion: tb_rom (DU8-SKY130 - Etapa 3.4)");
        $display("============================================================");

        // 1. Verificar programa de prueba en 00h..04h
        check_word(8'h00, 16'h100A, "00h: LDI R0, 10");
        check_word(8'h01, 16'h1114, "01h: LDI R1, 20");
        check_word(8'h02, 16'h3010, "02h: ADD R0, R1");
        check_word(8'h03, 16'h2800, "03h: MOV ACC, R0");
        check_word(8'h04, 16'hF000, "04h: HALT");

        // 2. Verificar que direcciones no usadas 05h..FFh devuelvan HALT (F000h)
        for (k = 5; k < 256; k = k + 1) begin
            check_word(k[7:0], 16'hF000, "Dir no usada -> HALT seguro");
        end

        $display("============================================================");
        $display(" Pruebas ejecutadas : %0d", test_count);
        $display(" Errores detectados : %0d", error_count);
        if (error_count == 0) begin
            $display(" RESULTADO          : PASS (rom 256x16 OK)");
        end else begin
            $display(" RESULTADO          : FAIL");
        end
        $display("============================================================");

        $finish;
    end

endmodule

`default_nettype wire
