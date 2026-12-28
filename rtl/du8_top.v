// ============================================================================
// Archivo      : rtl/du8_top.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Módulo       : du8_top
// Descripción  : Nivel superior del núcleo digital sintetizable del
//                microcontrolador DU8 v1. Integra:
//                  - rst_sync          (sincronizador de reset 2-FF)
//                  - du8_cpu           (CPU 8-bit Harvard, FSM 6 estados)
//                  - rom               (256 x 16 bits Mask-ROM / $readmemh)
//                  - data_bus_decoder  (bus de datos 8-bit sin triestado)
//                  - ram               (64 x 8 bits en flip-flops)
//                  - gpio              (8 líneas + 2-FF sync + mux PWM en GPIO0)
//                  - timer             (16 bits + prescaler + shadow latch)
//                  - pwm               (1 canal 8 bits + prescaler)
//                Sin buffers triestado internos: listo para flujo OpenLane 2
//                con sky130_fd_sc_hd y posterior integración a pads sky130_fd_io.
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

module du8_top #(
    parameter ROM_FILE = ""
) (
    input  wire       clk,       // Reloj del sistema (1 MHz objetivo inicial)
    input  wire       rst_n,     // Reset externo asíncrono activo en bajo
    input  wire [7:0] gpio_in,   // Entradas desde pads GPIO0-GPIO7
    output wire [7:0] gpio_out,  // Salidas hacia pads GPIO0-GPIO7 (GPIO0 mux PWM)
    output wire [7:0] gpio_oe,   // Output enable por pin (1=salida, 0=entrada)
    output wire       halted     // Indicador de estado HALT para verificación/PCB
);

    // Reset sincronizado en liberación
    wire        sync_rst_n;

    // Bus de instrucciones (Harvard)
    wire [7:0]  rom_addr;
    wire [15:0] rom_data;

    // Bus de datos (8 bits)
    wire [7:0]  data_addr;
    wire [7:0]  data_wdata;
    wire [7:0]  data_rdata;
    wire        data_we;
    wire        data_re;

    // Decodificación y retorno de esclavos
    wire        cs_ram;
    wire        cs_gpio;
    wire        cs_tmr;
    wire        cs_pwm;
    wire [1:0]  gpio_offset;
    wire [2:0]  tmr_offset;
    wire [1:0]  pwm_offset;

    wire [7:0]  rdata_ram;
    wire [7:0]  rdata_gpio;
    wire [7:0]  rdata_tmr;
    wire [7:0]  rdata_pwm;

    // Interconexión PWM -> GPIO0
    wire        pwm_en;
    wire        pwm_out;

    // ------------------------------------------------------------------------
    // 1. Sincronizador de reset
    // ------------------------------------------------------------------------
    rst_sync u_rst_sync (
        .clk        (clk),
        .ext_rst_n  (rst_n),
        .sync_rst_n (sync_rst_n)
    );

    // ------------------------------------------------------------------------
    // 2. Núcleo CPU DU8
    // ------------------------------------------------------------------------
    du8_cpu u_cpu (
        .clk        (clk),
        .rst_n      (sync_rst_n),
        .rom_addr   (rom_addr),
        .rom_data   (rom_data),
        .data_addr  (data_addr),
        .data_wdata (data_wdata),
        .data_rdata (data_rdata),
        .data_we    (data_we),
        .data_re    (data_re),
        .halted     (halted)
    );

    // ------------------------------------------------------------------------
    // 3. Memoria de programa (ROM 256 x 16 bits)
    // ------------------------------------------------------------------------
    rom #(
        .ROM_FILE (ROM_FILE)
    ) u_rom (
        .addr (rom_addr),
        .data (rom_data)
    );

    // ------------------------------------------------------------------------
    // 4. Decodificador del bus de datos
    // ------------------------------------------------------------------------
    data_bus_decoder u_bus_dec (
        .data_addr   (data_addr),
        .rdata_ram   (rdata_ram),
        .rdata_gpio  (rdata_gpio),
        .rdata_tmr   (rdata_tmr),
        .rdata_pwm   (rdata_pwm),
        .cs_ram      (cs_ram),
        .cs_gpio     (cs_gpio),
        .cs_tmr      (cs_tmr),
        .cs_pwm      (cs_pwm),
        .gpio_offset (gpio_offset),
        .tmr_offset  (tmr_offset),
        .pwm_offset  (pwm_offset),
        .data_rdata  (data_rdata)
    );

    // ------------------------------------------------------------------------
    // 5. Memoria de datos (RAM 64 x 8 bits en flip-flops)
    // ------------------------------------------------------------------------
    ram u_ram (
        .clk   (clk),
        .rst_n (sync_rst_n),
        .cs    (cs_ram),
        .we    (data_we),
        .re    (data_re),
        .addr  (data_addr[5:0]),
        .wdata (data_wdata),
        .rdata (rdata_ram)
    );

    // ------------------------------------------------------------------------
    // 6. Periférico GPIO (8 líneas + mux PWM en GPIO0)
    // ------------------------------------------------------------------------
    gpio u_gpio (
        .clk      (clk),
        .rst_n    (sync_rst_n),
        .cs       (cs_gpio),
        .we       (data_we),
        .re       (data_re),
        .offset   (gpio_offset),
        .wdata    (data_wdata),
        .rdata    (rdata_gpio),
        .pwm_en   (pwm_en),
        .pwm_out  (pwm_out),
        .gpio_in  (gpio_in),
        .gpio_out (gpio_out),
        .gpio_oe  (gpio_oe)
    );

    // ------------------------------------------------------------------------
    // 7. Periférico Timer de 16 bits
    // ------------------------------------------------------------------------
    timer u_timer (
        .clk    (clk),
        .rst_n  (sync_rst_n),
        .cs     (cs_tmr),
        .we     (data_we),
        .re     (data_re),
        .offset (tmr_offset),
        .wdata  (data_wdata),
        .rdata  (rdata_tmr)
    );

    // ------------------------------------------------------------------------
    // 8. Periférico PWM de 8 bits (canal único sobre GPIO0)
    // ------------------------------------------------------------------------
    pwm u_pwm (
        .clk     (clk),
        .rst_n   (sync_rst_n),
        .cs      (cs_pwm),
        .we      (data_we),
        .re      (data_re),
        .offset  (pwm_offset),
        .wdata   (data_wdata),
        .rdata   (rdata_pwm),
        .pwm_en  (pwm_en),
        .pwm_out (pwm_out)
    );

endmodule

`default_nettype wire
