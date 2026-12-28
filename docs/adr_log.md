# Registro de Decisiones Arquitectónicas (ADR) — DU8-SKY130

## ADR-001: Congelación de Arquitectura Base DU8 v1 (Etapa 1)

- **Estado**: Aprobado
- **Fecha**: 2026-12-27
- **Alcance**: Especificación congelada antes del inicio de desarrollo RTL (Etapa 2).

### Decisiones aprobadas

| ID | Tema | Decisión congelada |
|---|---|---|
| **D1** | Direccionamiento de `R0–R7` y `ACC` | Campos de registro de **4 bits**: `0h–7h` = `R0–R7`, `8h` = `ACC`, `9h–Fh` reservados (lectura `00h`, escritura ignorada). |
| **D2** | `INC` y `DEC` en ALU vs ISA | `alu.v` implementa las **10 operaciones** (`ADD, SUB, AND, OR, XOR, NOT, INC, DEC, CMP, PASS`), verificadas en `tb_alu.v`. El ISA v1 mantiene estrictamente los **16 opcodes** de 4 bits; `INC`/`DEC` quedan reservadas en la ALU para futuras extensiones. |
| **D3** | Mapa de registros periféricos | **12 registros (`F0h–FBh`)** dentro de la ventana `F0h–FFh`: GPIO (`F0h–F2h`), Timer 16-bit (`F3h–F8h` con `TMR_CTRL`, `TMR_STATUS` W1C y latch sombra en `CNT_H`), PWM (`F9h–FBh` con `PWM_PERIOD` programable). Direcciones `FCh–FFh` y `40h–EFh` leen `00h` e ignoran escrituras. |
| **D4** | Implementación física de ROM | **Mask-ROM sintetizable** (`case(addr)`) en `sky130_fd_sc_hd`, generada desde `.hex` para síntesis/P&R, con soporte `$readmemh` en simulación. |
| **D5** | `FLAGS` y saltos condicionales | Saltos v1: `JMP`, `JZ`, `JNZ`. Solo operaciones ALU aritmético-lógicas y `CMP` actualizan `FLAGS`. Convención de `C`: `C = 1` en acarreo (`ADD`/`INC`) y en préstamo/*borrow* (`SUB`/`DEC`/`CMP`, es decir `A < B` sin signo). |
| **D6** | Modo de direccionamiento `LD`/`ST` | Direccionamiento **directo de 8 bits** (`LD Rd, addr8`, `ST Rs, addr8`) cubriendo RAM (`00h–3Fh`) y periféricos (`F0h–FFh`). |
| **D7** | Máquina de estados de la CPU | **6 estados** (`FETCH`, `DECODE`, `EXECUTE`, `MEMORY_READ`, `MEMORY_WRITE`, `HALT`), absorbiendo `BRANCH` dentro de `EXECUTE`. |
| **D8** | Interfaz física de `du8_top` | Core digital sin triestado interno (`gpio_in[7:0]`, `gpio_out[7:0]`, `gpio_oe[7:0]`), sincronizador 2-FF en entradas y reset, prioridad de `PWM` sobre `GPIO0` cuando `PWM_CTRL.EN=1`, y salida de observación `halted`. Compatible tanto con padring standalone como con integración en Caravel en Etapas 9–10. |
