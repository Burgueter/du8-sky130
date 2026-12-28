// ============================================================================
// Archivo      : rtl/timer.v
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Módulo       : timer
// Descripción  : Temporizador ascendente de 16 bits con prescaler (/1, /8,
//                /64, /256), comparación (CMP), modo auto-reload, banderas
//                OVF y CMPF (W1C) y latch sombra para lectura coherente de
//                16 bits sobre bus de datos de 8 bits.
//                Registros MMIO (offset respecto a F3h):
//                  0 (F3h): TMR_CTRL   [0]=EN, [1]=SW_RST(auto-clear),
//                                      [2]=AUTO_RLD, [4:3]=PRESCALER
//                  1 (F4h): TMR_STATUS [0]=OVF(W1C), [1]=CMPF(W1C)
//                  2 (F5h): TMR_CNT_L  (leer captura CNT[15:8] en shadow_cnt_h)
//                  3 (F6h): TMR_CNT_H  (lee shadow_cnt_h; escribe CNT[15:8])
//                  4 (F7h): TMR_CMP_L  (reset FFh)
//                  5 (F8h): TMR_CMP_H  (reset FFh)
//                Código 100% sintetizable para Yosys / OpenLane 2 (sky130_fd_sc_hd).
// ============================================================================

`timescale 1ns/1ps
`default_nettype none

module timer (
    input  wire       clk,     // Reloj del sistema (1 MHz nominal)
    input  wire       rst_n,   // Reset asíncrono activo en bajo
    input  wire       cs,      // Chip select Timer (F3h-F8h)
    input  wire       we,      // Habilitación de escritura síncrona
    input  wire       re,      // Habilitación de lectura
    input  wire [2:0] offset,  // 0..5 -> F3h..F8h
    input  wire [7:0] wdata,   // Dato a escribir
    output reg  [7:0] rdata    // Dato leído
);

    reg        tmr_en;
    reg        auto_rld;
    reg [1:0]  prescaler;
    reg        flag_ovf;
    reg        flag_cmpf;
    reg [15:0] cnt;
    reg [15:0] cmp;
    reg [7:0]  shadow_cnt_h;
    reg [7:0]  pre_cnt;

    reg [7:0]  pre_top;
    wire       tick;
    wire       sw_rst_pulse;

    always @(*) begin
        case (prescaler)
            2'b00:   pre_top = 8'd0;   // /1
            2'b01:   pre_top = 8'd7;   // /8
            2'b10:   pre_top = 8'd63;  // /64
            default: pre_top = 8'd255; // /256
        endcase
    end

    assign sw_rst_pulse = cs && we && (offset == 3'd0) && wdata[1];
    assign tick         = tmr_en && (pre_cnt >= pre_top);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tmr_en       <= 1'b0;
            auto_rld     <= 1'b0;
            prescaler    <= 2'b00;
            flag_ovf     <= 1'b0;
            flag_cmpf    <= 1'b0;
            cnt          <= 16'h0000;
            cmp          <= 16'hFFFF;
            shadow_cnt_h <= 8'h00;
            pre_cnt      <= 8'h00;
        end else begin
            // Captura sombra de CNT_H al leer TMR_CNT_L (evita tearing 16-bit)
            if (cs && re && (offset == 3'd2)) begin
                shadow_cnt_h <= cnt[15:8];
            end

            // Limpieza W1C de banderas si software escribe 1 en TMR_STATUS
            if (cs && we && (offset == 3'd1)) begin
                if (wdata[0]) flag_ovf  <= 1'b0;
                if (wdata[1]) flag_cmpf <= 1'b0;
            end

            // Actualización de registros de control / comparación / conteo
            if (sw_rst_pulse) begin
                tmr_en       <= wdata[0];
                auto_rld     <= wdata[2];
                prescaler    <= wdata[4:3];
                cnt          <= 16'h0000;
                pre_cnt      <= 8'h00;
                shadow_cnt_h <= 8'h00;
            end else begin
                // Avance de prescaler y contador principal
                if (tmr_en) begin
                    if (tick) begin
                        pre_cnt <= 8'h00;
                        if (cnt == cmp) begin
                            flag_cmpf <= 1'b1;
                            if (auto_rld) begin
                                cnt <= 16'h0000;
                            end else if (cnt == 16'hFFFF) begin
                                flag_ovf <= 1'b1;
                                cnt      <= 16'h0000;
                            end else begin
                                cnt <= cnt + 16'd1;
                            end
                        end else if (cnt == 16'hFFFF) begin
                            flag_ovf <= 1'b1;
                            cnt      <= 16'h0000;
                        end else begin
                            cnt <= cnt + 16'd1;
                        end
                    end else begin
                        pre_cnt <= pre_cnt + 8'd1;
                    end
                end

                // Escrituras MMIO normales (prioridad de escritura sobre conteo)
                if (cs && we) begin
                    case (offset)
                        3'd0: begin
                            tmr_en    <= wdata[0];
                            auto_rld  <= wdata[2];
                            prescaler <= wdata[4:3];
                        end
                        3'd2: begin
                            cnt[7:0] <= wdata;
                        end
                        3'd3: begin
                            cnt[15:8]    <= wdata;
                            shadow_cnt_h <= wdata;
                        end
                        3'd4: begin
                            cmp[7:0] <= wdata;
                        end
                        3'd5: begin
                            cmp[15:8] <= wdata;
                        end
                        default: ;
                    endcase
                end
            end
        end
    end

    // Lectura combinacional MMIO
    always @(*) begin
        rdata = 8'h00;
        if (cs && re) begin
            case (offset)
                3'd0:    rdata = {3'b000, prescaler, auto_rld, 1'b0, tmr_en};
                3'd1:    rdata = {6'b000000, flag_cmpf, flag_ovf};
                3'd2:    rdata = cnt[7:0];
                3'd3:    rdata = shadow_cnt_h;
                3'd4:    rdata = cmp[7:0];
                3'd5:    rdata = cmp[15:8];
                default: rdata = 8'h00;
            endcase
        end
    end

endmodule

`default_nettype wire
