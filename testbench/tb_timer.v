// ============================================================================
// Archivo      : testbench/tb_timer.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Descripción  : Testbench auto-verificable para rtl/timer.v.
//                Valida reset, conteo ascendente /1 y prescaler /8, comparación
//                con auto-reload y bandera CMPF (W1C), desbordamiento FFFFh->0000h
//                y bandera OVF (W1C), SW_RST y lectura coherente con latch sombra
//                al cruzar 00FFh -> 0100h.
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

module tb_timer;

    reg        clk;
    reg        rst_n;
    reg        cs, we, re;
    reg  [2:0] offset;
    reg  [7:0] wdata;
    wire [7:0] rdata;

    integer test_count;
    integer error_count;
    reg [7:0] lo_val;
    reg [7:0] hi_val;

    initial clk = 1'b0;
    always #500 clk = ~clk;

    timer dut (
        .clk    (clk),
        .rst_n  (rst_n),
        .cs     (cs),
        .we     (we),
        .re     (re),
        .offset (offset),
        .wdata  (wdata),
        .rdata  (rdata)
    );

    task write_reg;
        input [2:0] t_off;
        input [7:0] t_val;
        begin
            @(negedge clk);
            cs     = 1'b1;
            we     = 1'b1;
            re     = 1'b0;
            offset = t_off;
            wdata  = t_val;
            @(posedge clk);
            #10;
            cs = 1'b0;
            we = 1'b0;
        end
    endtask

    task read_reg;
        input  [2:0] t_off;
        output [7:0] val;
        begin
            @(negedge clk);
            cs     = 1'b1;
            re     = 1'b1;
            we     = 1'b0;
            offset = t_off;
            #20;
            val = rdata;
            @(posedge clk); // Permite captura de shadow_cnt_h cuando t_off==2
            #10;
            cs = 1'b0;
            re = 1'b0;
        end
    endtask

    task check_eq;
        input [7:0]      got;
        input [7:0]      exp;
        input [8*32-1:0] desc;
        begin
            test_count = test_count + 1;
            if (got !== exp) begin
                error_count = error_count + 1;
                $display("[FAIL] %0s | esp=0x%02h obt=0x%02h", desc, exp, got);
            end
        end
    endtask

    initial begin
        $dumpfile("tb_timer.vcd");
        $dumpvars(0, tb_timer);

        test_count  = 0;
        error_count = 0;
        rst_n       = 1'b0;
        cs          = 1'b0;
        we          = 1'b0;
        re          = 1'b0;
        offset      = 3'd0;
        wdata       = 8'h00;

        $display("============================================================");
        $display(" Iniciando simulacion: tb_timer (DU8-SKY130 - Etapa 5.2)");
        $display("============================================================");

        #100;
        @(negedge clk);
        rst_n = 1'b1;

        // 1. Verificar valores de reset (CMP=FFFFh, CNT=0000h, STATUS=00h)
        read_reg(3'd4, lo_val); check_eq(lo_val, 8'hFF, "Reset TMR_CMP_L=FFh");
        read_reg(3'd5, hi_val); check_eq(hi_val, 8'hFF, "Reset TMR_CMP_H=FFh");
        read_reg(3'd1, lo_val); check_eq(lo_val, 8'h00, "Reset TMR_STATUS=00h");

        // 2. Comparación + Auto-reload: CMP = 0004h, prescaler=/1, EN=1, AUTO_RLD=1
        write_reg(3'd4, 8'h04); // CMP_L = 4
        write_reg(3'd5, 8'h00); // CMP_H = 0
        write_reg(3'd0, 8'b0000_0101); // EN=1, AUTO_RLD=1, PRE=/1
        // 4 flancos + 1 flanco durante write_reg(stop) = 5 ticks: 0->1->2->3->4->0
        repeat (4) @(posedge clk);
        write_reg(3'd0, 8'h00); // Detener en el 5to flanco exacto
        read_reg(3'd1, lo_val); check_eq(lo_val, 8'h02, "Bandera CMPF activada");
        read_reg(3'd2, lo_val); check_eq(lo_val, 8'h00, "Auto-reload reinicio CNT_L=00h");

        // Limpiar CMPF por W1C
        write_reg(3'd1, 8'h02);
        read_reg(3'd1, lo_val); check_eq(lo_val, 8'h00, "W1C limpia CMPF");

        // 3. Desbordamiento 16-bit (FFFFh -> 0000h) y bandera OVF
        write_reg(3'd4, 8'h10); // CMP = 0010h (lejos)
        write_reg(3'd2, 8'hFE); // CNT_L = FEh
        write_reg(3'd3, 8'hFF); // CNT_H = FFh -> CNT = FFFEh
        write_reg(3'd0, 8'b0000_0001); // EN=1, AUTO_RLD=0, PRE=/1
        // 1 flanco + 1 flanco durante write_reg(stop) = 2 ticks: FFFE->FFFF->0000
        @(posedge clk);
        write_reg(3'd0, 8'h00);
        read_reg(3'd1, lo_val); check_eq(lo_val, 8'h01, "Bandera OVF activada");
        read_reg(3'd2, lo_val); check_eq(lo_val, 8'h00, "CNT_L tras overflow=00h");
        read_reg(3'd3, hi_val); check_eq(hi_val, 8'h00, "CNT_H tras overflow=00h");
        write_reg(3'd1, 8'h01); // Limpiar OVF
        read_reg(3'd1, lo_val); check_eq(lo_val, 8'h00, "W1C limpia OVF");

        // 4. Latch sombra al cruzar 00FFh -> 0100h durante lectura
        write_reg(3'd2, 8'hFF); // CNT_L = FFh
        write_reg(3'd3, 8'h00); // CNT_H = 00h -> CNT = 00FFh
        write_reg(3'd0, 8'b0000_0001); // EN=1, PRE=/1
        // Leer CNT_L mientras CNT=00FFh; en el mismo flanco CNT pasa a 0100h,
        // pero shadow_cnt_h captura 00h coherente con FFh.
        read_reg(3'd2, lo_val);
        read_reg(3'd3, hi_val);
        write_reg(3'd0, 8'h00);
        check_eq(lo_val, 8'hFF, "Shadow test CNT_L=FFh");
        check_eq(hi_val, 8'h00, "Shadow test CNT_H=00h (coherente)");

        // 5. Prescaler /8 y SW_RST
        write_reg(3'd0, 8'b0000_1011); // PRE=/8 (01), SW_RST=1, EN=1
        repeat (15) @(posedge clk);   // 15 + 1 flanco en write_reg = 16 ciclos / 8 = 2 cuentas
        write_reg(3'd0, 8'h00);
        read_reg(3'd2, lo_val); check_eq(lo_val, 8'h02, "Prescaler /8: 16 ciclos = 2");

        $display("============================================================");
        $display(" Pruebas ejecutadas : %0d", test_count);
        $display(" Errores detectados : %0d", error_count);
        if (error_count == 0) begin
            $display(" RESULTADO          : PASS (timer 16-bit OK)");
        end else begin
            $display(" RESULTADO          : FAIL");
        end
        $display("============================================================");

        $finish;
    end

endmodule

`default_nettype wire
