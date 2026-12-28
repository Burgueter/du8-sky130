# DU8-SKY130 — Microcontrolador ASIC de 8 bits (SkyWater 130 nm)

Microcontrolador digital de **8 bits** con arquitectura e **ISA propia**, diseñado desde especificación y RTL en Verilog hasta **GDSII limpio** en tecnología **SkyWater 130 nm (`sky130_fd_sc_hd`)** mediante **Yosys** y **OpenLane 2 / OpenROAD**.

## Características principales
- **CPU de 8 bits**: banco de registros `R0–R7` + `ACC`, ALU de 8 bits con banderas `Z, C, N`, PC de 8 bits, IR de 16 bits, unidad de control FSM.
- **Memorias y periféricos**: Mask-ROM (`256 × 16b`), RAM (`64 × 8b`), GPIO de 8 líneas con sincronizador 2-FF, Timer de 16 bits con prescaler y canal PWM de 8 bits.
- **Toolchain propio**: ensamblador en Python (`firmware/assembler/du8_asm.py`) y 6 programas de verificación en ensamblador (`.asm` / `.hex`).

## Resultados verificados (Signoff OpenLane 2 — `du8_v1_run1`)
| Métrica | Valor verificado |
| --- | --- |
| Área de die (`du8_top`) | **94,967.8 µm²** (~0.095 mm²) |
| Celdas estándar (`sky130_fd_sc_hd`) | **4,712** (56.74% utilización) |
| Potencia estimada (1 MHz típica) | **66.89 µW** |
| Verificación física | **0 Magic DRC · 0 KLayout DRC · 0 Netgen LVS · 0 Antenas** |
| Temporización STA (9 esquinas) | **0 violaciones Setup / Hold** |
| Simulación RTL y Gate-Level | **15 testbenches RTL PASS · GLS post-síntesis y post-P&R 4/4 PASS** |

## Documentación
- [Especificación arquitectónica](docs/architecture.md)
- [Registro de decisiones (ADR)](docs/adr_log.md)
- [Reporte completo de validación](docs/validation_report.md)
- [Pinout y guía PCB](pcb/pinout_pads_pcb.md)

## Autor
**Diego Ulises Burguete Ruiz** — Ingeniería en Computación (IPN)
