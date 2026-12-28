# Etapa 10 — Interfaz Física SKY130A (Pads), Pinout y Especificación de PCB

> [!IMPORTANT]
> Los nombres de celdas de E/S y pines citados aquí fueron verificados directamente contra el PDK **SKY130A** instalado (`~/.volare/sky130A/libs.ref/sky130_fd_io/verilog/sky130_fd_io__blackbox.v` y `sky130_ef_io.v`).

---

## 1. Mapeo de señales RTL (`du8_top`) a Pads físicos SKY130A

Una señal RTL de `sky130_fd_sc_hd` (1.8 V) **nunca se conecta directamente a un pin externo**; cada pin atraviesa un pad de `sky130_fd_io` / `sky130_ef_io` con protección ESD y conversión de dominio de tensión (`1.8 V` núcleo ↔ `3.3 V` I/O).

### 1.1 Lista de pads del chip (16 pads totales — encapsulado sugerido QFN-16 o integración Caravel)

| # Pin | Señal externa | Dirección | Celda SKY130A verificada | Conexión con `du8_top` y configuración de pad |
|---:|---|---|---|---|
| 1 | `VDDIO` | Alimentación I/O | `sky130_ef_io__vddio_hvc_clamped_pad` | 3.3 V anillo E/S + clamp ESD de alto voltaje |
| 2 | `VSSIO` | Tierra I/O | `sky130_ef_io__vssio_hvc_clamped_pad` | 0 V tierra de E/S |
| 3 | `VCCD` | Alimentación Core | `sky130_ef_io__vccd_lvc_clamped_pad` | 1.8 V alimentación del núcleo `sky130_fd_sc_hd` |
| 4 | `VSSD` | Tierra Core | `sky130_ef_io__vssd_lvc_clamped_pad` | 0 V tierra digital del núcleo |
| 5 | `CLK` | Entrada | `sky130_ef_io__gpiov2_pad_wrapped` (`sky130_fd_io__top_gpiov2`) | `OE_N=1`, `INP_DIS=0`, `DM=3'b001` (entrada digital pura, alta Z), `VTRIP_SEL=0` (CMOS) → `du8_top.clk` |
| 6 | `RESET_N` | Entrada (activo bajo) | `sky130_ef_io__gpiov2_pad_wrapped` | `OE_N=1`, `INP_DIS=0`, `DM=3'b010` (entrada con pull-up resistivo interno) → `du8_top.rst_n` |
| 7 | `GPIO0_PWM` | Bidireccional / PWM | `sky130_ef_io__gpiov2_pad_wrapped` | `OUT=gpio_out[0]`, `OE_N=~gpio_oe[0]`, `IN->gpio_in[0]`, `DM=3'b110` (push-pull fuerte cuando `OE_N=0`), `SLOW=0` |
| 8 | `GPIO1` | Bidireccional | `sky130_ef_io__gpiov2_pad_wrapped` | `OUT=gpio_out[1]`, `OE_N=~gpio_oe[1]`, `IN->gpio_in[1]`, `DM=3'b110` |
| 9 | `GPIO2` | Bidireccional | `sky130_ef_io__gpiov2_pad_wrapped` | `OUT=gpio_out[2]`, `OE_N=~gpio_oe[2]`, `IN->gpio_in[2]`, `DM=3'b110` |
| 10 | `GPIO3` | Bidireccional | `sky130_ef_io__gpiov2_pad_wrapped` | `OUT=gpio_out[3]`, `OE_N=~gpio_oe[3]`, `IN->gpio_in[3]`, `DM=3'b110` |
| 11 | `GPIO4` | Bidireccional | `sky130_ef_io__gpiov2_pad_wrapped` | `OUT=gpio_out[4]`, `OE_N=~gpio_oe[4]`, `IN->gpio_in[4]`, `DM=3'b110` |
| 12 | `GPIO5` | Bidireccional | `sky130_ef_io__gpiov2_pad_wrapped` | `OUT=gpio_out[5]`, `OE_N=~gpio_oe[5]`, `IN->gpio_in[5]`, `DM=3'b110` |
| 13 | `GPIO6` | Bidireccional | `sky130_ef_io__gpiov2_pad_wrapped` | `OUT=gpio_out[6]`, `OE_N=~gpio_oe[6]`, `IN->gpio_in[6]`, `DM=3'b110` |
| 14 | `GPIO7` | Bidireccional | `sky130_ef_io__gpiov2_pad_wrapped` | `OUT=gpio_out[7]`, `OE_N=~gpio_oe[7]`, `IN->gpio_in[7]`, `DM=3'b110` |
| 15 | `HALTED` | Salida de prueba | `sky130_ef_io__gpiov2_pad_wrapped` | `OUT=du8_top.halted`, `OE_N=0`, `INP_DIS=1`, `DM=3'b110` (LED indicador en PCB) |
| 16 | `VSSD_2` | Tierra adicional | `sky130_ef_io__vssd_lvc_clamped_pad` | Segundo retorno de tierra para reducir rebote de masa (*ground bounce*) |

- **Esquinas del padring**: 4 × `sky130_ef_io__corner_pad` + celdas de continuidad de bus `sky130_ef_io__com_bus_slice_*`.
- **Señales de control estático en `sky130_fd_io__top_gpiov2`**: `HLD_H_N=1`, `ENABLE_H=1`, `ENABLE_VDDIO=1`, `ENABLE_INP_H=0`, `ANALOG_EN=0`, `HLD_OVR=0`.

### 1.2 Alternativa de fabricación recomendada para primer ASIC: Integración en **Caravel**
Para un primer ASIC individual, diseñar y certificar un padring completo con sello de oblea (*seal ring*) y calificación ESD desde cero es costoso y riesgoso. Como `du8_top` mide apenas **~0.095 mm²** y expone `clk`, `rst_n`, `gpio_in[7:0]`, `gpio_out[7:0]`, `gpio_oe[7:0]` y `halted`, encaja de inmediato dentro de **`user_project_wrapper` de Caravel** (que ya incluye padring certificado SKY130A, 38 pines `io_in`/`io_out`/`io_oeb`, regulador, analizador lógico y PCB portadora estándar).
- Mapeo directo en Caravel:
  - `io_in[15:8]` → `du8_top.gpio_in[7:0]`
  - `du8_top.gpio_out[7:0]` → `io_out[15:8]`
  - `~du8_top.gpio_oe[7:0]` → `io_oeb[15:8]` *(activo en bajo en Caravel)*
  - `du8_top.halted` → `io_out[16]` (`io_oeb[16] = 1'b0`)

---

## 2. Especificación de PCB de evaluación y validación experimental

### 2.1 Alimentación (doble riel regulado y filtrado)
- **Entrada**: USB-C 5 V (o bornera 5 V) con protección contra inversión de polaridad y fusible rearmable PTC 500 mA.
- **LDO 3.3 V (`VDDIO`)**: regulador de bajo ruido (ej. MCP1700-3302 o TLV75533) para anillo de E/S y periféricos externos.
- **LDO 1.8 V (`VCCD`)**: regulador dedicado (ej. MCP1700-1802 o TLV75518) alimentado desde 3.3 V para secuenciación segura (`VDDIO` sube igual o antes que `VCCD`, cumpliendo las reglas eléctricas de `sky130_fd_io`).
- **Desacoplo obligatorio**:
  - `100 nF` (X7R 0603) + `1 µF` lo más cerca posible de cada pin `VCCD` y `VDDIO` (< 3 mm de pista), más bulk de `10 µF` por riel.
  - Plano de tierra continuo en capa inferior (PCB de 2 o 4 capas).
  - Jumpers de medición de corriente (`J_IVCCD`, `J_IVDDIO`) en serie con ambos rieles para medir consumo real con multímetro/amperímetro.

### 2.2 Reloj (`CLK` — 1 MHz) y Reset (`RESET_N`)
- **Oscilador de 1 MHz**: oscilador CMOS integrado de 3.3 V (ej. ECS-2100 / ASE-1.000MHZ) con resistencia serie de amortiguamiento `33 Ω` cerca de la fuente + header seleccionable para inyectar reloj variable desde generador de funciones (para caracterizar $f_{\max}$ real en laboratorio).
- **Reset (`RESET_N`)**: pulsador táctil a GND + resistencia pull-up `10 kΩ` a `VDDIO` + condensador `100 nF` a GND (constante RC ≈ 1 ms) + diodo de descarga rápida o supervisor de tensión 3.3 V (ej. MCP100-300).

### 2.3 Interfaz de usuario y pruebas de laboratorio
- **LED indicador en `HALTED`** (con buffer o resistencia `1 kΩ` limitando corriente a < 2 mA).
- **Banco de 4 interruptores DIP en `GPIO4–GPIO7`** con pull-down/pull-up `10 kΩ` para inyectar entradas digitales de prueba.
- **4 LEDs de baja corriente en `GPIO1–GPIO3`** + **punto de prueba BNC/pin-header con GND adyacente en `GPIO0_PWM`** para medir frecuencia, periodo y *duty cycle* del PWM directamente en osciloscopio.
- **Etapa de potencia externa opcional para motor DC**: MOSFET N-channel de compuerta lógica (`3.3 V`, ej. IRLZ44N / AO3400) + resistencia de compuerta `100 Ω` + pull-down `100 kΩ` + diodo *flyback* Schottky (1N5819) alimentado desde fuente separada del motor.

### 2.4 Protocolo de validación experimental en banco (tras fabricación)
1. **Inspección de cortos** entre `VDDIO`, `VCCD` y `GND` antes de energizar.
2. **Encendido con fuente limitada en corriente** (`I_lim = 20 mA` en 3.3 V y 1.8 V); verificar corriente en reposo bajo `RESET_N = 0`.
3. **Inyección de `CLK = 1 MHz`** y liberación de `RESET_N`; verificar transición del LED `HALTED` a `1`.
4. **Verificación GPIO**: conmutar DIP switches en entradas y confirmar reflejo esperado en `GPIO[3:1]`.
5. **Verificación PWM en osciloscopio sobre `GPIO0_PWM`**: medir $f_{\text{PWM}} = 50\text{ kHz}$ y $\text{Duty} = 50\%$ (firmware `prog06_asic_demo`).
6. **Barrido de frecuencia (*Shmoo*)**: incrementar `CLK` desde 1 MHz con generador externo para medir la $f_{\max}$ real del silicio frente al límite STA.
