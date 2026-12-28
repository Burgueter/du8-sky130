// ============================================================================
// Archivo      : testbench/tb_cpu.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Descripción  : Testbench auto-verificable para rtl/du8_cpu.v acoplado a ROM
//                y RAM. Ejecuta:
//                  - Programa 1 (Sec. 14): LDI R0,10; LDI R1,20; ADD R0,R1;
//                                          MOV ACC,R0; HALT -> R0=1Eh, ACC=1Eh
//                  - Programa 2 (Cobertura total de los 16 opcodes): bucle
//                    sumador (1..5=0Fh), ST/LD RAM, AND, OR, XOR, NOT, CMP,
//                    JZ tomado/no tomado, JNZ tomado/no tomado, JMP, MOV, HALT.
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

`include "du8_defs.vh"

module tb_cpu;

    reg         clk;
    reg         rst_n;
    reg         prog_sel; // 0: test01_add, 1: test02_isa_full

    wire [7:0]  rom_addr;
    wire [15:0] rom_data_0;
    wire [15:0] rom_data_1;
    wire [15:0] rom_data;

    wire [7:0]  data_addr;
    wire [7:0]  data_wdata;
    wire [7:0]  data_rdata;
    wire        data_we;
    wire        data_re;
    wire        halted;
    wire        ram_cs;

    integer test_count;
    integer error_count;
    integer cycles;

    initial clk = 1'b0;
    always #500 clk = ~clk;

    rom #(.ROM_FILE("firmware/programs/test01_add.hex")) u_rom0 (
        .addr (rom_addr),
        .data (rom_data_0)
    );

    rom #(.ROM_FILE("firmware/programs/test02_isa_full.hex")) u_rom1 (
        .addr (rom_addr),
        .data (rom_data_1)
    );

    assign rom_data = prog_sel ? rom_data_1 : rom_data_0;
    assign ram_cs   = (data_addr[7:6] == 2'b00);

    ram u_ram (
        .clk   (clk),
        .rst_n (rst_n),
        .cs    (ram_cs),
        .we    (data_we),
        .re    (data_re),
        .addr  (data_addr[5:0]),
        .wdata (data_wdata),
        .rdata (data_rdata)
    );

    du8_cpu dut (
        .clk        (clk),
        .rst_n      (rst_n),
        .rom_addr   (rom_addr),
        .rom_data   (rom_data),
        .data_addr  (data_addr),
        .data_wdata (data_wdata),
        .data_rdata (data_rdata),
        .data_we    (data_we),
        .data_re    (data_re),
        .halted     (halted)
    );

    task check_val;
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

    task run_until_halt;
        input integer max_cycles;
        begin
            cycles = 0;
            while (!halted && (cycles < max_cycles)) begin
                @(posedge clk);
                #10;
                cycles = cycles + 1;
            end
            test_count = test_count + 1;
            if (!halted) begin
                error_count = error_count + 1;
                $display("[FAIL] Timeout esperando HALT (%0d ciclos)", max_cycles);
            end
        end
    endtask

    initial begin
        $dumpfile("tb_cpu.vcd");
        $dumpvars(0, tb_cpu);

        test_count  = 0;
        error_count = 0;

        $display("============================================================");
        $display(" Iniciando simulacion: tb_cpu (DU8-SKY130 - Etapa 4.3)");
        $display("============================================================");

        // --------------------------------------------------------------------
        // PROGRAMA 1: Primer programa de prueba (Sec. 14)
        // --------------------------------------------------------------------
        prog_sel = 1'b0;
        rst_n    = 1'b0;
        repeat (2) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;

        run_until_halt(50);
        $display("  [Prog 1] Detenido en %0d ciclos | PC=0x%02h R0=0x%02h R1=0x%02h ACC=0x%02h",
                 cycles, rom_addr, dut.u_regs.r0, dut.u_regs.r1, dut.u_regs.acc);

        check_val(dut.u_regs.r0,  8'h1E, "Prog1: R0 == 30 (1Eh)");
        check_val(dut.u_regs.r1,  8'h14, "Prog1: R1 == 20 (14h)");
        check_val(dut.u_regs.acc, 8'h1E, "Prog1: ACC == 30 (1Eh)");
        check_val(rom_addr,       8'h04, "Prog1: PC detenido en 04h");

        // --------------------------------------------------------------------
        // PROGRAMA 2: Cobertura completa de los 16 opcodes + RAM + bucle
        // --------------------------------------------------------------------
        @(negedge clk);
        prog_sel = 1'b1;
        rst_n    = 1'b0;
        repeat (2) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;

        run_until_halt(200);
        $display("  [Prog 2] Detenido en %0d ciclos | PC=0x%02h R1=0x%02h R4=0x%02h R5=0x%02h ACC=0x%02h",
                 cycles, rom_addr, dut.u_regs.r1, dut.u_regs.r4, dut.u_regs.r5, dut.u_regs.acc);

        check_val(dut.u_regs.r0,     8'h00, "Prog2: R0 contador final == 00h");
        check_val(dut.u_regs.r1,     8'h0F, "Prog2: R1 suma 1..5 == 0Fh");
        check_val(dut.u_regs.r4,     8'h0F, "Prog2: R4 leido de RAM[10h]");
        check_val(dut.u_regs.r5,     8'h55, "Prog2: R5 tras AND/OR/XOR/NOT");
        check_val(dut.u_regs.acc,    8'h55, "Prog2: ACC tras MOV ACC, R5");
        check_val(u_ram.mem[6'h10],  8'h0F, "Prog2: RAM[10h] == 0Fh");
        check_val(u_ram.mem[6'h11],  8'h55, "Prog2: RAM[11h] == 55h");
        check_val(rom_addr,          8'h1C, "Prog2: PC detenido en 1Ch");

        $display("============================================================");
        $display(" Pruebas ejecutadas : %0d", test_count);
        $display(" Errores detectados : %0d", error_count);
        if (error_count == 0) begin
            $display(" RESULTADO          : PASS (du8_cpu 16 opcodes OK)");
        end else begin
            $display(" RESULTADO          : FAIL");
        end
        $display("============================================================");

        $finish;
    end

endmodule

`default_nettype wire
