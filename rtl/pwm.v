// ============================================================================
// Archivo      : rtl/pwm.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Módulo       : pwm
// Descripción  : Generador PWM de 1 canal de 8 bits con prescaler (/1, /4, /16,
//                /64), periodo programable, duty cycle programable y salida
//                registrada libre de glitches.
//                Registros MMIO (offset respecto a F9h):
//                  0 (F9h): PWM_CTRL   [0]=EN, [2:1]=PRESCALER (00=/1,01=/4,10=/16,11=/64)
//                  1 (FAh): PWM_PERIOD (reset FFh) -> Periodo = (PERIOD + 1) ticks
//                  2 (FBh): PWM_DUTY   (reset 00h) -> Alto mientras cnt < DUTY
//                Frecuencia: f_PWM = f_CLK / (N_pre * (PWM_PERIOD + 1))
//                Duty cycle: Duty  = PWM_DUTY / (PWM_PERIOD + 1)
//                Código 100% sintetizable para Yosys / OpenLane 2 (sky130_fd_sc_hd).
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

module pwm (
    input  wire       clk,      // Reloj del sistema (1 MHz nominal)
    input  wire       rst_n,    // Reset asíncrono activo en bajo
    // Interfaz bus MMIO
    input  wire       cs,       // Chip select PWM (F9h-FBh)
    input  wire       we,       // Habilitación de escritura síncrona
    input  wire       re,       // Habilitación de lectura
    input  wire [1:0] offset,   // 0: CTRL, 1: PERIOD, 2: DUTY
    input  wire [7:0] wdata,    // Dato a escribir
    output reg  [7:0] rdata,    // Dato leído
    // Salidas hacia GPIO0 (mux de pin)
    output wire       pwm_en,   // 1 cuando PWM está habilitado
    output reg        pwm_out   // Señal PWM digital registrada (sin glitches)
);

    reg       en_reg;
    reg [1:0] prescaler;
    reg [7:0] pwm_period;
    reg [7:0] pwm_duty;
    reg [5:0] pre_cnt;
    reg [7:0] pwm_cnt;

    reg [5:0] pre_top;
    wire      tick;

    always @(*) begin
        case (prescaler)
            2'b00:   pre_top = 6'd0;  // /1
            2'b01:   pre_top = 6'd3;  // /4
            2'b10:   pre_top = 6'd15; // /16
            default: pre_top = 6'd63; // /64
        endcase
    end

    assign pwm_en = en_reg;
    assign tick   = en_reg && (pre_cnt >= pre_top);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            en_reg     <= 1'b0;
            prescaler  <= 2'b00;
            pwm_period <= 8'hFF;
            pwm_duty   <= 8'h00;
            pre_cnt    <= 6'd0;
            pwm_cnt    <= 8'd0;
            pwm_out    <= 1'b0;
        end else begin
            // Operación del generador PWM
            if (!en_reg) begin
                pre_cnt <= 6'd0;
                pwm_cnt <= 8'd0;
                pwm_out <= 1'b0;
            end else begin
                pwm_out <= (pwm_cnt < pwm_duty);
                if (tick) begin
                    pre_cnt <= 6'd0;
                    if (pwm_cnt >= pwm_period) begin
                        pwm_cnt <= 8'd0;
                    end else begin
                        pwm_cnt <= pwm_cnt + 8'd1;
                    end
                end else begin
                    pre_cnt <= pre_cnt + 6'd1;
                end
            end

            // Escrituras MMIO
            if (cs && we) begin
                case (offset)
                    2'd0: begin
                        en_reg    <= wdata[0];
                        prescaler <= wdata[2:1];
                        if (!wdata[0]) begin
                            pre_cnt <= 6'd0;
                            pwm_cnt <= 8'd0;
                            pwm_out <= 1'b0;
                        end
                    end
                    2'd1: pwm_period <= wdata;
                    2'd2: pwm_duty   <= wdata;
                    default: ;
                endcase
            end
        end
    end

    // Lectura combinacional MMIO
    always @(*) begin
        rdata = 8'h00;
        if (cs && re) begin
            case (offset)
                2'd0:    rdata = {5'b00000, prescaler, en_reg};
                2'd1:    rdata = pwm_period;
                2'd2:    rdata = pwm_duty;
                default: rdata = 8'h00;
            endcase
        end
    end

endmodule

`default_nettype wire
