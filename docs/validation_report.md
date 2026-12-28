# Reporte de Validación Completo — DU8-SKY130 v1 (Etapas 1 a 9)

## 1. Estado global por fase de ingeniería (Criterios Sec. 13)

| Fase | Estado | Evidencia real verificada |
|---|---|---|
| **Etapa 1 — Arquitectura e ISA** | **Completada** | `docs/architecture.md`, `docs/adr_log.md` (ADR-001 aprobado) |
| **Etapas 2–7 — Simulación funcional RTL** | **Completada (PASS)** | 15 testbenches en Icarus Verilog 14.0 (`-g2005 -Wall`), **0 errores** |
| **Etapa 8 — Síntesis lógica SKY130A** | **Completada (PASS)** | Yosys 0.72+141 (`sky130_fd_sc_hd`): **2,857 celdas**, **34,943.51 µm²**, **0 latches**, GLS **4/4 PASS** |
| **Etapa 9 — Diseño físico ASIC (OpenLane 2 / OpenROAD)** | **Completada (GDSII limpio)** | Run `du8_v1_run1` (78/78 etapas): **0 Magic DRC**, **0 KLayout DRC**, **0 Netgen LVS**, **0 Antenna**, **0 Setup/Hold STA** (9 esquinas), GLS post-P&R **4/4 PASS** |
| **Etapa 10 — Padframe/Caravel, Fabricación y PCB** | **Especificada / Pendiente de fabricación** | `pcb/pinout_pads_pcb.md` lista; la validación experimental en silicio requiere fabricación real en foundry |

> **Distinción estricta (Sec. 13)**: Se han completado y verificado **simulación RTL**, **síntesis lógica**, **implementación física (P&R + GDSII)**, **signoff STA/DRC/LVS/Antenna** y **simulación Gate-Level post-P&R**. Esto **NO** sustituye la fabricación física ni las pruebas experimentales en silicio/PCB.

---

## 2. Resultados reales de simulación RTL y Gate-Level

| Etapa | Testbench | Pruebas | Errores | Resultado |
|---|---|---:|---:|---|
| 2 | `testbench/tb_alu.v` | 457 | 0 | PASS |
| 3.1 | `testbench/tb_register_bank.v` | 32 | 0 | PASS |
| 3.2 | `testbench/tb_program_counter.v` | 11 | 0 | PASS |
| 3.3 | `testbench/tb_ram.v` | 136 | 0 | PASS |
| 3.4 | `testbench/tb_rom.v` (Mask-ROM + `$readmemh`) | 256 × 2 | 0 | PASS |
| 3.5 | `testbench/tb_rst_sync.v` | 5 | 0 | PASS |
| 4.1 | `testbench/tb_instruction_decoder.v` | 16 | 0 | PASS |
| 4.2 | `testbench/tb_control_unit.v` | 14 | 0 | PASS |
| 4.3 | `testbench/tb_cpu.v` (`test01_add` + `test02_isa_full`) | 14 | 0 | PASS |
| 5.1 | `testbench/tb_gpio.v` | 14 | 0 | PASS |
| 5.2 | `testbench/tb_timer.v` | 13 | 0 | PASS |
| 5.3 | `testbench/tb_pwm.v` | 9 | 0 | PASS |
| 5.4 | `testbench/tb_data_bus_decoder.v` (00h–FFh) | 256 | 0 | PASS |
| 7 | `testbench/tb_du8.v` (5 programas + reset en caliente) | 26 | 0 | PASS |
| 7 | `testbench/tb_du8_asic.v` (Mask-ROM sintetizable) | 4 | 0 | PASS |
| 8 | `testbench/tb_du8_gls.v` (post-síntesis `du8_top_synth.v`) | 4 | 0 | PASS |
| 9 | `testbench/tb_du8_gls.v` (post-P&R `du8_top.nl.v`) | 4 | 0 | PASS |

---

## 3. Resultados reales de OpenLane 2 / OpenROAD (Etapa 9 — `du8_v1_run1`)

Fuente: `physical_design/reports/openlane_metrics.json` y `physical_design/gds/du8_top.gds` (`9.5 MB`).

### 3.1 Área, celdas y enrutamiento (`sky130_fd_sc_hd`)
- **Área de die (macro `du8_top`)**: **`94,967.8 µm²`** (~0.095 mm², ≈ 308 × 308 µm)
- **Área de core**: **`84,878.9 µm²`**
- **Área de celdas estándar (post-P&R)**: **`48,157.4 µm²`**
- **Utilización final del core**: **`56.74%`**
- **Número total de celdas estándar (incl. CTS/buffers/tie/hold)**: **`4,712`**
- **Longitud total de cableado (`wirelength`)**: **`125,664 µm`**
- **Potencia total estimada (OpenSTA, 1 MHz típica)**: **`66.89 µW`** (`50.54 µW` interna + `16.29 µW` conmutación + `59.1 nW` fuga)

### 3.2 Verificación física y manufacturabilidad (Signoff)
- **OpenROAD Detailed Routing DRC**: **`0`** violaciones ✅
- **Magic DRC**: **`0`** violaciones ✅
- **KLayout DRC**: **`0`** violaciones ✅
- **Netgen LVS**: **`0`** errores (correspondencia exacta layout vs netlist) ✅
- **Antenas (nets y pines)**: **`0`** violaciones ✅

### 3.3 Análisis Estático de Temporización (STA multiesquina — 9 esquinas a 1 MHz)
- **Violaciones de Setup (todas las 9 esquinas)**: **`0`** ✅
  - Peor Setup Slack global (`max_ss_100C_1v60`): **`+976.26 ns`**
  - Peor Setup Slack reg-a-reg (`max_ss_100C_1v60`): **`+989.11 ns`** (camino crítico interno ≈ `10.89 ns` en peor esquina lenta 100 °C / 1.60 V; ≈ `5.48 ns` en típica 25 °C / 1.80 V)
- **Violaciones de Hold (todas las 9 esquinas)**: **`0`** ✅
  - Peor Hold Slack (`min_ff_n40C_1v95`): **`+0.110 ns`**
- **Observación técnica (DRV en esquina lenta extrema `ss_100C_1v60`)**:
  - En esquinas `tt_025C_1v80` y `ff_n40C_1v95`: **0 violaciones de max-slew y 0 de max-cap**.
  - En la esquina lenta extrema `ss_100C_1v60` (100 °C, 1.60 V): `max_slew` alcanza `1.76 ns` frente al límite de `1.50 ns` (`-0.26 ns`, `631` pines en `max_ss` / `10` pines `max_cap`).
  - **Acción recomendada antes de tape-out real**: añadir `"DESIGN_REPAIR_MAX_SLEW_PCT": 20` y `"DESIGN_REPAIR_MAX_CAP_PCT": 20` en `config.json` y correr `du8_v1_run2` para cerrar también 0 DRV en la esquina extrema `ss_100C_1v60`.
