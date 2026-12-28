// ============================================================================
// Archivo      : testbench/tb_ram.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Descripción  : Testbench auto-verificable para rtl/ram.v.
//                Valida reset de las 64 posiciones, escritura/lectura completa
//                de 00h a 3Fh, protección de cs=0 y we=0, salida 00h cuando
//                re=0 o cs=0, lectura/escritura simultánea y reset en caliente.
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

module tb_ram;

    reg        clk;
    reg        rst_n;
    reg        cs;
    reg        we;
    reg        re;
    reg  [5:0] addr;
    reg  [7:0] wdata;
    wire [7:0] rdata;

    integer test_count;
    integer error_count;
    integer k;

    initial clk = 1'b0;
    always #500 clk = ~clk;

    ram dut (
        .clk   (clk),
        .rst_n (rst_n),
        .cs    (cs),
        .we    (we),
        .re    (re),
        .addr  (addr),
        .wdata (wdata),
        .rdata (rdata)
    );

    task check_read;
        input       t_cs;
        input       t_re;
        input [5:0] t_addr;
        input [7:0] exp_data;
        input [8*32-1:0] desc;
        begin
            cs   = t_cs;
            re   = t_re;
            we   = 1'b0;
            addr = t_addr;
            #20;
            test_count = test_count + 1;
            if (rdata !== exp_data) begin
                error_count = error_count + 1;
                $display("[FAIL] %0s | addr=0x%02h cs=%b re=%b | esp=0x%02h obt=0x%02h",
                         desc, t_addr, t_cs, t_re, exp_data, rdata);
            end
        end
    endtask

    task write_ram;
        input       t_cs;
        input       t_we;
        input [5:0] t_addr;
        input [7:0] t_wdata;
        begin
            @(negedge clk);
            cs    = t_cs;
            we    = t_we;
            re    = 1'b0;
            addr  = t_addr;
            wdata = t_wdata;
            @(posedge clk);
            #10;
            we = 1'b0;
        end
    endtask

    initial begin
        $dumpfile("tb_ram.vcd");
        $dumpvars(0, tb_ram);

        test_count  = 0;
        error_count = 0;
        rst_n       = 1'b0;
        cs          = 1'b0;
        we          = 1'b0;
        re          = 1'b0;
        addr        = 6'd0;
        wdata       = 8'h00;

        $display("============================================================");
        $display(" Iniciando simulacion: tb_ram (DU8-SKY130 - Etapa 3.3)");
        $display("============================================================");

        // 1. Verificar reset de todas las 64 posiciones
        #100;
        @(negedge clk);
        rst_n = 1'b1;
        for (k = 0; k < 64; k = k + 1) begin
            check_read(1'b1, 1'b1, k[5:0], 8'h00, "Reset RAM 64 posiciones");
        end

        // 2. Escribir patrón único en las 64 posiciones (00h..3Fh)
        for (k = 0; k < 64; k = k + 1) begin
            write_ram(1'b1, 1'b1, k[5:0], (k[7:0] ^ 8'hA5));
        end

        // 3. Leer y comprobar independencia de las 64 posiciones
        for (k = 0; k < 64; k = k + 1) begin
            check_read(1'b1, 1'b1, k[5:0], (k[7:0] ^ 8'hA5), "Lectura patron 64 bytes");
        end

        // 4. Protección cuando cs=0 o we=0
        write_ram(1'b0, 1'b1, 6'h00, 8'hFF); // cs=0 no debe escribir
        write_ram(1'b1, 1'b0, 6'h3F, 8'hFF); // we=0 no debe escribir
        check_read(1'b1, 1'b1, 6'h00, (8'h00 ^ 8'hA5), "Proteccion cs=0 en dir 00h");
        check_read(1'b1, 1'b1, 6'h3F, (8'h3F ^ 8'hA5), "Proteccion we=0 en dir 3Fh");

        // 5. Lectura deshabilitada (cs=0 o re=0) debe retornar 00h
        check_read(1'b0, 1'b1, 6'h00, 8'h00, "Salida 00h con cs=0");
        check_read(1'b1, 1'b0, 6'h00, 8'h00, "Salida 00h con re=0");

        // 6. Lectura y escritura simultánea (cs=1, we=1, re=1)
        @(negedge clk);
        cs    = 1'b1;
        we    = 1'b1;
        re    = 1'b1;
        addr  = 6'h10;
        wdata = 8'hC3;
        #20;
        test_count = test_count + 1;
        if (rdata !== (8'h10 ^ 8'hA5)) begin
            error_count = error_count + 1;
            $display("[FAIL] R/W simultanea pre-flanco | esp=0x%02h obt=0x%02h",
                     (8'h10 ^ 8'hA5), rdata);
        end
        @(posedge clk);
        #20;
        test_count = test_count + 1;
        if (rdata !== 8'hC3) begin
            error_count = error_count + 1;
            $display("[FAIL] R/W simultanea post-flanco | esp=0xC3 obt=0x%02h", rdata);
        end
        we = 1'b0;

        // 7. Reset en caliente
        #100;
        rst_n = 1'b0;
        #20;
        check_read(1'b1, 1'b1, 6'h10, 8'h00, "Reset en caliente dir 10h");
        check_read(1'b1, 1'b1, 6'h3F, 8'h00, "Reset en caliente dir 3Fh");

        $display("============================================================");
        $display(" Pruebas ejecutadas : %0d", test_count);
        $display(" Errores detectados : %0d", error_count);
        if (error_count == 0) begin
            $display(" RESULTADO          : PASS (ram 64x8 OK)");
        end else begin
            $display(" RESULTADO          : FAIL");
        end
        $display("============================================================");

        $finish;
    end

endmodule

`default_nettype wire
