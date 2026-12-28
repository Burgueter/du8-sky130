// ============================================================================
// Archivo      : rtl/gpio.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Módulo       : gpio
// Descripción  : Periférico GPIO de 8 líneas bidireccionales sin triestado
//                interno (compatible con sky130_fd_sc_hd y pads sky130_fd_io).
//                Registros MMIO (offset respecto a F0h):
//                  0 (F0h): GPIO_DIR (R/W, reset 00h) - 0=entrada, 1=salida
//                  1 (F1h): GPIO_OUT (R/W, reset 00h) - dato de salida
//                  2 (F2h): GPIO_IN  (RO)             - entradas sincronizadas (2-FF)
//                Prioridad de pin GPIO0 (ADR-001 D8):
//                  Cuando pwm_en == 1, GPIO0 se fuerza a salida con pwm_out.
//                Código 100% sintetizable para Yosys / OpenLane 2 (sky130_fd_sc_hd).
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

module gpio (
    input  wire       clk,       // Reloj del sistema (1 MHz nominal)
    input  wire       rst_n,     // Reset asíncrono activo en bajo
    // Interfaz bus MMIO
    input  wire       cs,        // Chip select GPIO (F0h-F2h)
    input  wire       we,        // Habilitación de escritura síncrona
    input  wire       re,        // Habilitación de lectura
    input  wire [1:0] offset,    // 0: DIR, 1: OUT, 2: IN
    input  wire [7:0] wdata,     // Dato a escribir
    output reg  [7:0] rdata,     // Dato leído
    // Multiplexación PWM en GPIO0
    input  wire       pwm_en,    // 1 = PWM controla GPIO0
    input  wire       pwm_out,   // Señal digital PWM
    // Interfaz hacia pads físicos SKY130A
    input  wire [7:0] gpio_in,   // Entradas asíncronas desde pads
    output wire [7:0] gpio_out,  // Salidas hacia pads
    output wire [7:0] gpio_oe    // Output enable activo en alto (OE_N = ~gpio_oe)
);

    reg [7:0] gpio_dir;
    reg [7:0] gpio_out_reg;
    reg [7:0] in_sync1;
    reg [7:0] in_sync2;

    // Escritura de registros y sincronizador de 2 flip-flops para gpio_in
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            gpio_dir     <= 8'h00;
            gpio_out_reg <= 8'h00;
            in_sync1     <= 8'h00;
            in_sync2     <= 8'h00;
        end else begin
            in_sync1 <= gpio_in;
            in_sync2 <= in_sync1;

            if (cs && we) begin
                case (offset)
                    2'd0: gpio_dir     <= wdata;
                    2'd1: gpio_out_reg <= wdata;
                    default: ; // GPIO_IN es solo lectura; 2'd3 reservado
                endcase
            end
        end
    end

    // Lectura combinacional de registros MMIO
    always @(*) begin
        rdata = 8'h00;
        if (cs && re) begin
            case (offset)
                2'd0:    rdata = gpio_dir;
                2'd1:    rdata = gpio_out_reg;
                2'd2:    rdata = in_sync2;
                default: rdata = 8'h00;
            endcase
        end
    end

    // Salidas y habilitación hacia pads (prioridad de PWM sobre GPIO0)
    assign gpio_oe[7:1]  = gpio_dir[7:1];
    assign gpio_out[7:1] = gpio_out_reg[7:1];
    assign gpio_oe[0]    = pwm_en ? 1'b1    : gpio_dir[0];
    assign gpio_out[0]   = pwm_en ? pwm_out : gpio_out_reg[0];

endmodule

`default_nettype wire
