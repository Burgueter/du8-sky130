# Revisión Crítica y Especificación Arquitectónica — DU8-SKY130 v1 (Etapa 1)

> [!IMPORTANT]
> Este documento constituye la **revisión arquitectónica inicial (Etapa 1)** de **DU8-SKY130 v1**. No se ha escrito ningún archivo RTL todavía. Varias inconsistencias menores y decisiones de diseño identificadas en la Sección 2 requieren aprobación explícita (ver **Registro de Decisiones D1–D8** al final) antes de congelar la especificación y comenzar la **Etapa 2 (ALU de 8 bits y su testbench)**.

---

## 1. Diagrama de bloques definitivo (propuesta DU8 v1)

El diseño se divide claramente en un **núcleo digital sintetizable (`du8_top`)** —sin buffers triestado internos, compatible con `sky130_fd_sc_hd` y OpenLane 2— y una futura **capa física de pads (`du8_chip` / Caravel)** en las Etapas 9–10.

```mermaid
flowchart LR
    subgraph EXT["Interfaz Externa (hacia Pads SKY130A)"]
        CLK["CLK (1 MHz)"]
        RSTN["RESET_N"]
        GPIN["gpio_in[7:0]"]
        GPOUT["gpio_out[7:0]"]
        GPOE["gpio_oe[7:0]"]
        HALT_PIN["halted (opcional)"]
    end

    subgraph TOP["du8_top (Core Digital SKY130A - sky130_fd_sc_hd)"]
        RSTSYNC["rst_sync (2-FF)"]

        subgraph CPU["Núcleo CPU DU8"]
            PC["program_counter (8b)"]
            IR["IR (16b)"]
            DEC["instruction_decoder"]
            CTRL["control_unit (FSM)"]
            REGS["register_bank (R0-R7 + ACC)"]
            ALU["alu (8b + Z,C,N)"]
            FLAGS["FLAGS (Z,C,N)"]
            MAR["MAR (8b)"]
            MDR["MDR (8b)"]
        end

        ROM["rom (256 x 16b Mask-ROM)"]
        DEC_BUS["data_bus_decoder"]
        RAM["ram (64 x 8b FF)"]
        GPIO["gpio (8 líneas + 2-FF sync)"]
        TMR["timer (16b + prescaler)"]
        PWM["pwm (1 canal 8b)"]
        PINMUX["Mux Pin GPIO0 / PWM"]
    end

    CLK --> RSTSYNC
    RSTN --> RSTSYNC
    PC -->|"rom_addr[7:0]"| ROM
    ROM -->|"rom_data[15:0]"| IR
    IR --> DEC
    DEC --> CTRL
    CTRL --> PC
    CTRL --> REGS
    CTRL --> ALU
    CTRL --> FLAGS
    CTRL --> MAR
    CTRL --> MDR
    REGS --> ALU
    ALU --> REGS
    ALU --> FLAGS
    FLAGS --> CTRL
    REGS --> MDR
    DEC --> MAR

    MAR -->|"data_addr[7:0]"| DEC_BUS
    MDR -->|"data_wdata[7:0]"| DEC_BUS
    CTRL -->|"data_we / data_re"| DEC_BUS
    DEC_BUS -->|"data_rdata[7:0]"| MDR
    MDR --> REGS

    DEC_BUS <--> RAM
    DEC_BUS <--> GPIO
    DEC_BUS <--> TMR
    DEC_BUS <--> PWM

    GPIN --> GPIO
    GPIO --> PINMUX
    PWM -->|"pwm_out / pwm_en"| PINMUX
    PINMUX --> GPOUT
    PINMUX --> GPOE
    CTRL --> HALT_PIN
```

---

## 2. Análisis de coherencia de las especificaciones

Se auditaron las especificaciones de las Secciones 1 a 14 de la propuesta preliminar. El diseño base es **viable, compacto y realista** para un primer ASIC en SKY130A, pero presenta **8 puntos de incoherencia o ambigüedad** que deben resolverse antes de escribir Verilog:

| # | Hallazgo / Inconsistencia | Impacto técnico | Propuesta de resolución (pendiente de aprobación) |
|---|---|---|---|
| **I1** | **Direccionamiento de `ACC` junto a `R0–R7`**: El programa de prueba (Sec. 14) incluye `ADD R0, R1` (estilo registro-registro) y `MOV ACC, R0`. Con 8 registros generales (`R0–R7`) se requieren 3 bits, pero al sumar `ACC` existen **9 registros direccionables**, que no caben en 3 bits. | Sin un campo de 4 bits para registros, `MOV ACC, R0` no puede codificarse de forma ortogonal. | **D1**: Usar campos de registro de **4 bits** (`0h–7h` = `R0–R7`, `8h` = `ACC`, `9h–Fh` reservados). En instrucciones de 16 bits con opcode de 4 bits (`4 + 4 + 8 = 16`), encaja al bit exacto para `LDI`, `LD`, `ST` y sobran 4 bits en formato R. |
| **I2** | **Operaciones `INC` y `DEC` de la ALU sin opcode propio en el ISA**: La ALU especifica 10 operaciones (`ADD, SUB, AND, OR, XOR, NOT, INC, DEC, CMP, PASS`), pero los 16 opcodes de 4 bits ya están completamente ocupados por el ISA definido en Sec. 5. | En `du8_top`, Yosys podará lógica muerta si ningún estado de la CPU selecciona `INC` o `DEC`. | **D2**: Mantener las 10 operaciones en `alu.v` y verificarlas todas en `tb_alu.v` (cumpliendo Sec. 4.3 y Criterio 1), reservando `INC`/`DEC` para futuras revisiones; *alternativa*: codificarlas como sub-opcodes en el campo `[3:0]` de `NOT` (ampliaría el ensamblador a 18 mnemónicos manteniendo 16 opcodes de 4 bits). |
| **I3** | **Conteo de registros periféricos (`F0h–F9h` = 10 registros)**: Un Timer de 16 bits con `CTRL`, `STATUS`, `CNT_L/H` y `CMP_L/H` (6 regs) + GPIO (3 regs) + PWM con `CTRL`, `DUTY`, `PERIOD` (3 regs) suman **12 registros**, excediendo por 2 el rango `F0h–F9h`. | Si se limita estrictamente a 10 registros, hay que fusionar `TMR_CTRL/STATUS` y fijar el periodo del PWM a 256 cuentas. | **D3**: Expandir la ventana de periféricos a **12 registros (`F0h–FBh`)** dentro de la página `F0h–FFh` (misma decodificación `addr[7:4] == 4'hF`), o mantener **10 registros (`F0h–F9h`)** fusionando `TMR_CSR` y dejando periodo PWM fijo en 256 ciclos (con prescaler en `PWM_CTRL`). |
| **I4** | **ROM "programable" vs implementación física en `sky130_fd_sc_hd`**: La tecnología CMOS estándar no posee memoria no volátil regrabable (Flash/EEPROM). Un bloque `rom.v` sintetizado en celdas estándar es una **Mask-ROM fija** en silicio. | El chip fabricado solo ejecutará el programa sintetizado antes del tape-out (aunque en simulación cargue cualquier `.hex`). | **D4**: Aceptar **Mask-ROM sintetizable** (generada automáticamente desde `.hex` a `case(addr)`) para v1, pudiendo cargar un firmware multi-demo seleccionable mediante entradas GPIO al reset. Dejar SRAM de programa + cargador serie para v2. |
| **I5** | **Banderas `C` y `N` sin saltos condicionales asociados y convención de `C` en resta**: El ISA incluye `JMP, JZ, JNZ`, pero no `JC/JN`. Además, `SUB` y `CMP` requieren convención explícita para `C` (*borrow* vs *not-borrow*). | `CMP` permite evaluar `==` y `!=` con `JZ/JNZ`, pero no `<` o `>` en software. La convención de `C` debe ser idéntica entre ALU, testbench y documentación. | **D5**: Mantener el ISA estricto de 16 instrucciones en v1 (`JMP, JZ, JNZ`) y fijar la convención de `C` en `SUB`/`CMP`: **`C = 1` cuando hay préstamo (*borrow*, es decir `A < B` sin signo)**, y `C = 1` cuando hay acarreo en `ADD` (`A + B > 255`). Solo instrucciones ALU aritmético-lógicas y `CMP` actualizan `FLAGS`. |
| **I6** | **Modo de direccionamiento de `LD`/`ST`**: No se especificó si `LD`/`ST` son directos (`addr8`), indirectos por registro o relativos. | Sin direccionamiento directo de 8 bits, acceder a periféricos en `F0h–FFh` requiere instrucciones extra. | **D6**: Fijar direccionamiento **directo de 8 bits** (`LD Rd, addr8`, `ST Rs, addr8`), cubriendo en una sola instrucción tanto la RAM (`00h–3Fh`) como los periféricos (`F0h–FFh`). |
| **I7** | **Estados de la FSM (`BRANCH` separado vs integrado en `EXECUTE`) y actualización del `PC`**: La Sec. 4.4 pide analizar si los 7 estados pueden simplificarse. | A 1 MHz (1000 ns/ciclo), el camino combinacional no es limitante; la elección es simplicidad vs trazabilidad. | **D7**: **Opción A (6 estados)**: integrar `BRANCH` en `EXECUTE` (`FETCH, DECODE, EXECUTE, MEMORY_READ, MEMORY_WRITE, HALT`). **Opción B (7 estados)**: mantener `BRANCH` explícito tal como lista Sec. 4.4. En ambos casos, `PC` se actualiza al final de la instrucción (en `HALT` queda congelado en la dirección del `HALT`). |
| **I8** | **Multiplexación `GPIO0`/`PWM`, ausencia de triestado interno y sincronización de entradas**: En SKY130A (`sky130_fd_io__top_gpiov2`), los pines bidireccionales se controlan fuera del core mediante `IN`, `OUT` y `OE_N`. Además, `GPIO_IN` y `RESET_N` son asíncronos. | Usar `inout`/`1'bz` dentro de `du8_top` falla en síntesis/P&R OpenLane 2; leer pines externos sin sincronizador provoca metaestabilidad en silicio. | **D8**: Exponer `gpio_in[7:0]`, `gpio_out[7:0]` y `gpio_oe[7:0]` en `du8_top`; dar prioridad a `PWM` sobre `GPIO0` cuando `PWM_CTRL.EN == 1`; incluir sincronizador 2-FF en `gpio_in` y sincronizador de liberación en `RESET_N`; añadir señal opcional `halted` para verificación en laboratorio. |

---

## 3. Formato binario de las 16 instrucciones (16 bits fijos)

Todas las instrucciones miden exactamente **16 bits (`IR[15:0]`)** y usan el mismo campo de opcode en los 4 bits más significativos (`[15:12]`).

### Codificación del campo de registro (4 bits: `Rd` / `Rs`)

| Código Binario | Hex | Registro | Comportamiento lectura / escritura |
|---|---|---|---|
| `0000` – `0111` | `0h` – `7h` | `R0` – `R7` | Lectura / escritura normal (8 bits) |
| `1000` | `8h` | `ACC` | Acumulador (8 bits, lectura / escritura normal) |
| `1001` – `1111` | `9h` – `Fh` | Reservado | Lectura devuelve `00h`; escritura ignorada |

### Los 4 formatos de instrucción

```text
Formato R (Registro-Registro: MOV, ADD, SUB, AND, OR, XOR, NOT, CMP)
 15  14  13  12 | 11  10   9   8 |  7   6   5   4 |  3   2   1   0
+---------------+----------------+----------------+----------------+
|  OPCODE (4b)  |     Rd (4b)    |     Rs (4b)    |   0000 (rsv)   |
+---------------+----------------+----------------+----------------+
Nota: en NOT, Rs debe ser 0000 (ignorado). En CMP, Rd actúa como Ra y no se escribe.

Formato I (Inmediato / Memoria Directa: LDI, LD, ST)
 15  14  13  12 | 11  10   9   8 |  7   6   5   4   3   2   1   0
+---------------+----------------+---------------------------------+
|  OPCODE (4b)  |   Rd/Rs (4b)   |       IMM8 / ADDR8 (8b)         |
+---------------+----------------+---------------------------------+
Nota: LDI usa Rd + IMM8; LD usa Rd + ADDR8; ST usa Rs (en [11:8]) + ADDR8.

Formato J (Salto: JMP, JZ, JNZ)
 15  14  13  12 | 11  10   9   8 |  7   6   5   4   3   2   1   0
+---------------+----------------+---------------------------------+
|  OPCODE (4b)  |   0000 (rsv)   |      ROM_ADDR8 (8b)             |
+---------------+----------------+---------------------------------+

Formato S (Sistema: NOP, HALT)
 15  14  13  12 | 11  10   9   8   7   6   5   4   3   2   1   0
+---------------+-------------------------------------------------+
|  OPCODE (4b)  |                  0000_0000_0000                 |
+---------------+-------------------------------------------------+
```

---

## 4. Tabla completa de opcodes y semántica

| Bin | Hex | Mnemónico | Fmt | Sintaxis | Semántica RTL | Actualiza `FLAGS` (`Z,C,N`) | Actualización de `PC` |
|---|---|---|---|---|---|---|---|
| `0000` | `0h` | `NOP` | S | `NOP` | Sin efecto | No | `PC + 1` |
| `0001` | `1h` | `LDI` | I | `LDI Rd, imm8` | `Rd <= imm8` | No | `PC + 1` |
| `0010` | `2h` | `MOV` | R | `MOV Rd, Rs` | `Rd <= Rs` | No | `PC + 1` |
| `0011` | `3h` | `ADD` | R | `ADD Rd, Rs` | `{C, Rd} <= Rd + Rs` | `Z, C, N` | `PC + 1` |
| `0100` | `4h` | `SUB` | R | `SUB Rd, Rs` | `Rd <= Rd - Rs`; `C <= (Rd < Rs)` | `Z, C, N` | `PC + 1` |
| `0101` | `5h` | `AND` | R | `AND Rd, Rs` | `Rd <= Rd & Rs` | `Z, C=0, N` | `PC + 1` |
| `0110` | `6h` | `OR` | R | `OR Rd, Rs` | `Rd <= Rd \| Rs` | `Z, C=0, N` | `PC + 1` |
| `0111` | `7h` | `XOR` | R | `XOR Rd, Rs` | `Rd <= Rd ^ Rs` | `Z, C=0, N` | `PC + 1` |
| `1000` | `8h` | `NOT` | R | `NOT Rd` | `Rd <= ~Rd` | `Z, C=0, N` | `PC + 1` |
| `1001` | `9h` | `CMP` | R | `CMP Ra, Rb` | `tmp = Ra - Rb`; `C <= (Ra < Rb)` | `Z, C, N` | `PC + 1` |
| `1010` | `Ah` | `LD` | I | `LD Rd, addr8` | `Rd <= DATA_BUS[addr8]` | No | `PC + 1` |
| `1011` | `Bh` | `ST` | I | `ST Rs, addr8` | `DATA_BUS[addr8] <= Rs` | No | `PC + 1` |
| `1100` | `Ch` | `JMP` | J | `JMP addr8` | Salto incondicional | No | `addr8` |
| `1101` | `Dh` | `JZ` | J | `JZ addr8` | Salto si `Z == 1` | No | `Z ? addr8 : PC + 1` |
| `1110` | `Eh` | `JNZ` | J | `JNZ addr8` | Salto si `Z == 0` | No | `!Z ? addr8 : PC + 1` |
| `1111` | `Fh` | `HALT` | S | `HALT` | Congela CPU hasta `RESET_N` | No | `PC` (sin cambio) |

### Verificación con el primer programa de prueba (Sec. 14)

| Dir ROM | Ensamblador | Codificación Binaria | Hex | Efecto esperado |
|---|---|---|---|---|
| `00h` | `LDI R0, 10` | `0001_0000_0000_1010` | `100Ah` | `R0 = 0Ah (10)` |
| `01h` | `LDI R1, 20` | `0001_0001_0001_0100` | `1114h` | `R1 = 14h (20)` |
| `02h` | `ADD R0, R1` | `0011_0000_0001_0000` | `3010h` | `R0 = 1Eh (30)`, `Z=0, C=0, N=0` |
| `03h` | `MOV ACC, R0` | `0010_1000_0000_0000` | `2800h` | `ACC = 1Eh (30)` |
| `04h` | `HALT` | `1111_0000_0000_0000` | `F000h` | CPU detenida (`R0=1Eh`, `ACC=1Eh`, `PC=04h`) |

---

## 5. Mapa de memoria definitivo (Arquitectura Harvard)

Al ser arquitectura **Harvard**, el espacio de instrucciones y el espacio de datos son independientes:

### 5.1 Espacio de Programa (Bus de Instrucciones — 8 bits de dirección, palabras de 16 bits)

| Rango | Capacidad | Recurso | Acceso | Comportamiento en Reset |
|---|---|---|---|---|
| `00h – FFh` | 256 × 16 bits (512 bytes) | **ROM interna** | Solo lectura (CPU `FETCH`) | `PC <= 00h`; contenido fijo (Mask-ROM / `.hex`) |

### 5.2 Espacio de Datos (Bus de Datos — 8 bits de dirección, palabras de 8 bits)

| Rango | Decodificación (`addr[7:0]`) | Capacidad | Recurso | Comportamiento en acceso |
|---|---|---|---|---|
| `00h – 3Fh` | `addr[7:6] == 2'b00` | 64 × 8 bits | **RAM interna (FFs)** | Lectura/Escritura (`LD`/`ST`); reset a `00h` |
| `40h – EFh` | Resto | 176 bytes | **No asignado / Reservado** | Lectura devuelve `00h`; escritura ignorada |
| `F0h – FFh` | `addr[7:4] == 4'hF` | 16 bytes (12 usados propuestos) | **Periféricos (MMIO)** | Lectura/Escritura según tabla de Sec. 6; huecos leen `00h` y descartan escritura |

**Regla de lectura/escritura simultánea en RAM**: La arquitectura no tiene pipeline ni DMA; la FSM realiza estrictamente una única operación por ciclo (`MEMORY_READ` o `MEMORY_WRITE`), por lo que nunca ocurren lecturas y escrituras simultáneas en hardware. Aun así, en `ram.v` se definirá comportamiento determinista *write-first* o lectura síncrona/combinacional explícita para pruebas unitarias en `tb_ram.v`.

---

## 6. Mapa de registros periféricos (Propuesta D3 — 12 registros en `F0h–FBh`)

> [!NOTE]
> Se presenta la propuesta recomendada de **12 registros (`F0h–FBh`)** porque separa limpiamente control y estado del Timer e incorpora periodo programable en el PWM sin costo significativo de decodificación (`addr[7:4] == 4'hF`). Si prefieres ceñirte estrictamente a 10 registros (`F0h–F9h`), se indica abajo cómo compactarlo (Opción D3-B).

| Dir | Nombre | Periférico | Acceso | Reset | Descripción de bits |
|---|---|---|---|---|---|
| `F0h` | `GPIO_DIR` | GPIO | R/W | `00h` | `[7:0]` Dirección por pin: `0`=Entrada, `1`=Salida |
| `F1h` | `GPIO_OUT` | GPIO | R/W | `00h` | `[7:0]` Dato de salida cuando `GPIO_DIR[i]=1` |
| `F2h` | `GPIO_IN` | GPIO | RO | `00h` | `[7:0]` Estado sincronizado (2-FF) de los pines externos (escritura ignorada) |
| `F3h` | `TMR_CTRL` | Timer 16b | R/W | `00h` | `[0]` `EN`, `[1]` `SW_RST` (auto-clear o pulso), `[2]` `AUTO_RLD` (reinicia al llegar a `CMP`), `[4:3]` `PRESCALER` (`00`=/1, `01`=/8, `10`=/64, `11`=/256) |
| `F4h` | `TMR_STATUS` | Timer 16b | R/W1C | `00h` | `[0]` `OVF` (desbordamiento `FFFFh->0000h`, limpiar escribiendo `1`), `[1]` `CMPF` (`CNT==CMP`, limpiar escribiendo `1`) |
| `F5h` | `TMR_CNT_L` | Timer 16b | R/W | `00h` | `[7:0]` Byte bajo del contador. Leer `TMR_CNT_L` captura `CNT[15:8]` en un latch sombra para lectura coherente |
| `F6h` | `TMR_CNT_H` | Timer 16b | R/W | `00h` | `[7:0]` Byte alto del contador (lee desde el latch sombra para evitar *tearing* de 16 bits) |
| `F7h` | `TMR_CMP_L` | Timer 16b | R/W | `FFh` | `[7:0]` Byte bajo del valor de comparación |
| `F8h` | `TMR_CMP_H` | Timer 16b | R/W | `FFh` | `[7:0]` Byte alto del valor de comparación |
| `F9h` | `PWM_CTRL` | PWM | R/W | `00h` | `[0]` `EN` (habilita PWM y asigna `GPIO0` a salida PWM), `[2:1]` `PRESCALER` (`00`=/1, `01`=/4, `10`=/16, `11`=/64) |
| `FAh` | `PWM_PERIOD` | PWM | R/W | `FFh` | `[7:0]` Periodo (valor máximo del contador). $f_{\text{PWM}} = \frac{f_{\text{CLK}}}{N_{\text{pre}} \cdot (\text{PERIOD}+1)}$ |
| `FBh` | `PWM_DUTY` | PWM | R/W | `00h` | `[7:0]` Ciclo de trabajo (`pwm_out = (pwm_cnt < PWM_DUTY)`). `00h` = 0%, `> PERIOD` = 100% |
| `FCh–FFh` | Reservado | — | RO | `00h` | Lectura `00h`, escritura ignorada |

*Alternativa D3-B (10 registros exactos `F0h–F9h`)*: fusionar `TMR_CTRL` y `TMR_STATUS` en un único registro `TMR_CSR` (`F3h`) y fijar el periodo del PWM a 256 cuentas eliminando `PWM_PERIOD` (dejando `PWM_CTRL` en `F8h` y `PWM_DUTY` en `F9h`).

---

## 7. Diagrama de buses internos

No existen buses triestado internos; toda la distribución de datos se implementa mediante multiplexores dedicados (100% sintetizables y libres de contención en SKY130A).

```mermaid
flowchart TD
    subgraph IBUS["Bus de Instrucciones (Harvard - Solo Lectura)"]
        PC_OUT["PC[7:0]"] -->|"rom_addr[7:0]"| ROM_BLK["ROM 256x16"]
        ROM_BLK -->|"rom_data[15:0]"| IR_IN["IR[15:0]"]
    end

    subgraph DATAPATH["Datapath Interno de la CPU (8 bits)"]
        RB["Register Bank (R0-R7, ACC)"]
        RB -->|"rs_a[7:0] (Rd)"| ALU_A["ALU Entrada A"]
        RB -->|"rs_b[7:0] (Rs)"| ALU_B["ALU Entrada B"]
        ALU_A & ALU_B --> ALU_BLK["ALU (8b)"]
        ALU_BLK -->|"alu_y[7:0]"| WB_MUX["Mux Write-Back"]
        IMM["IR[7:0] (imm8)"] --> WB_MUX
        MDR_RD["MDR[7:0]"] --> WB_MUX
        WB_MUX -->|"wb_data[7:0]"| RB
    end

    subgraph DBUS["Bus de Datos (8b dir / 8b datos - Muxed, sin triestado)"]
        IR_ADDR["IR[7:0] (addr8)"] --> MAR_REG["MAR[7:0]"]
        RB -->|"rs_a[7:0] (ST)"| MDR_REG["MDR[7:0]"]
        MAR_REG -->|"data_addr[7:0]"| DEC_D["Bus Decoder"]
        MDR_REG -->|"data_wdata[7:0]"| SLAVES["RAM / GPIO / Timer / PWM"]
        DEC_D -->|"cs_ram, cs_gpio, cs_tmr, cs_pwm"| SLAVES
        SLAVES -->|"rdata_ram, rdata_gpio, rdata_tmr, rdata_pwm"| RDATA_MUX["Mux Lectura Bus Datos"]
        RDATA_MUX -->|"data_rdata[7:0]"| MDR_REG
    end
```

---

## 8. Máquina de estados de la CPU (FSM)

Propuesta recomendada de **6 estados** (absorbiendo `BRANCH` en `EXECUTE`, codificable en 3 bits) — con la opción D7-B de mantener `BRANCH` como 7.º estado independiente si se prefiere trazabilidad literal de la Sec. 4.4.

```mermaid
stateDiagram-v2
    [*] --> FETCH : "RESET_N = 0"
    FETCH --> DECODE : "IR <= rom_data"
    DECODE --> HALT : "op == HALT"
    DECODE --> EXECUTE : "otras instrucciones"

    EXECUTE --> MEMORY_READ : "op == LD (MAR <= addr8)"
    EXECUTE --> MEMORY_WRITE : "op == ST (MAR <= addr8, MDR <= Rs)"
    EXECUTE --> FETCH : "NOP/LDI/MOV/ALU/CMP/JMP/JZ/JNZ (actualiza PC)"

    MEMORY_READ --> FETCH : "MDR <= data_rdata, Rd <= data_rdata, PC <= PC+1"
    MEMORY_WRITE --> FETCH : "data_we = 1 (escribe RAM/Perif), PC <= PC+1"

    HALT --> HALT : "Congelado hasta RESET_N = 0"
```

### Temporización por tipo de instrucción (CPI determinista, sin pipeline)

| Clase de instrucción | Secuencia de estados | Ciclos de reloj (CPI) | Tiempo a 1 MHz |
|---|---|---|---|
| `NOP`, `LDI`, `MOV`, ALU, `CMP`, `JMP`, `JZ`, `JNZ` | `FETCH` → `DECODE` → `EXECUTE` | **3 ciclos** (4 con `BRANCH` separado) | 3 µs |
| `LD` | `FETCH` → `DECODE` → `EXECUTE` → `MEMORY_READ` | **4 ciclos** | 4 µs |
| `ST` | `FETCH` → `DECODE` → `EXECUTE` → `MEMORY_WRITE` | **4 ciclos** | 4 µs |
| `HALT` | `FETCH` → `DECODE` → `HALT` | Detenido | — |

**Ventajas de usar `MAR` y `MDR` con `MEMORY_READ`/`MEMORY_WRITE`**:
- Al llegar a `MEMORY_WRITE`, `data_addr` (`MAR`) y `data_wdata` (`MDR`) están registrados y 100% estables durante todo el ciclo en que `data_we` está activo, eliminando pulsos espúreos (*glitches*) en escrituras a RAM y periféricos.
- En `MEMORY_READ`, la dirección ya está estable desde el inicio del ciclo, dando todo el periodo de reloj para el multiplexor de lectura de RAM/periféricos y la captura en `Rd` y `MDR`.

---

## 9. Lista de módulos RTL

Se respeta la estructura solicitada en la Sección 10 y se proponen **3 módulos de soporte justificados** para limpieza estructural y cumplimiento de buenas prácticas ASIC:

### Módulos base (Sec. 10)
1. `rtl/alu.v` — ALU combinacional de 8 bits con las 10 operaciones (`ADD, SUB, AND, OR, XOR, NOT, INC, DEC, CMP, PASS`) y salidas `result`, `flag_z`, `flag_c`, `flag_n`.
2. `rtl/register_bank.v` — Banco `R0–R7` + `ACC` (9 registros de 8 bits, 2 puertos de lectura combinacionales, 1 puerto de escritura síncrono, reset a `00h`).
3. `rtl/program_counter.v` — Registro `PC` de 8 bits con señales `pc_inc`, `pc_load`, `pc_load_val` y reset a `00h`.
4. `rtl/instruction_decoder.v` — Decodificador combinacional puro de `IR[15:0]` hacia señales de control estructuradas (`opcode`, `rd`, `rs`, `imm8`, `alu_op`, flags de tipo de instrucción).
5. `rtl/control_unit.v` — FSM de la CPU y generación de habilitaciones síncronas (`ir_we`, `reg_we`, `flags_we`, `mar_we`, `mdr_we`, `data_we`, `data_re`, `pc_inc`, `pc_load`, `halted`).
6. `rtl/ram.v` — Memoria RAM de 64 × 8 bits implementada con flip-flops (reset definido a `00h`, escritura síncrona, lectura determinista).
7. `rtl/rom.v` — Memoria ROM de 256 × 16 bits: estructura `case(addr)` sintetizable para ASIC, con soporte de carga `.hex` (`$readmemh`) en simulación y script generador en `firmware/assembler/`.
8. `rtl/gpio.v` — 8 líneas GPIO con `GPIO_DIR`, `GPIO_OUT`, `GPIO_IN`, sincronizador 2-FF en entradas y lógica de multiplexación con `PWM` en `GPIO0`.
9. `rtl/timer.v` — Temporizador de 16 bits ascendente con prescaler, comparación, auto-reload, banderas `OVF`/`CMPF` (W1C) y latch sombra para lectura coherente de `CNT_H`.
10. `rtl/pwm.v` — Generador PWM de 1 canal de 8 bits con prescaler, `PWM_PERIOD`, `PWM_DUTY` y salida registrada sin glitches.
11. `rtl/du8_top.v` — Integración de nivel superior del núcleo digital (`du8_core` + memorias + periféricos).

### Módulos adicionales propuestos (justificados)
12. `rtl/du8_defs.vh` — Archivo de definiciones compartidas (`localparam` / `` `define `` de opcodes, códigos de `alu_op`, direcciones MMIO y estados FSM) para evitar divergencias entre módulos.
13. `rtl/data_bus_decoder.v` — Decodificador del bus de datos (`RAM` `00h–3Fh`, `GPIO` `F0h–F2h`, `Timer` `F3h–F8h`, `PWM` `F9h–FBh`, y retorno seguro `00h` en direcciones no asignadas).
14. `rtl/rst_sync.v` — Sincronizador de reset (*asynchronous assert, synchronous deassert*) de 2 flip-flops para proteger la salida de reset del chip frente a metaestabilidad.

---

## 10. Riesgos técnicos del diseño (RTL → SKY130A → Laboratorio)

| Riesgo | Severidad | Causa raíz | Mitigación en DU8 v1 |
|---|---|---|---|
| **Mask-ROM no modificable en silicio** | Alta | Sin Flash/SRAM cargable, un bug en el firmware queda grabado en el ASIC. | Verificación exhaustiva en simulación RTL y post-síntesis (gate-level) + programa multi-modo seleccionable por pines GPIO. |
| **Multiplexor de lectura 64:1 de la RAM en FFs** | Media | 64 registros de 8 bits sintetizan en un árbol de multiplexores considerable y ~512 FFs. | Totalmente manejable en SKY130A a 1 MHz; aislar el camino mediante `MAR`/`MDR` registrados para evitar rutas críticas largas. |
| **Metaestabilidad en `GPIO_IN` y `RESET_N`** | Alta | Señales externas asíncronas respecto al reloj de 1 MHz. | Sincronizador 2-FF obligatorio en `gpio.v` y `rst_sync.v`. |
| **Lectura incoherente del Timer de 16 bits** | Media | El contador puede cruzar de `xxFFh` a `(xx+1)00h` entre la lectura de `TMR_CNT_L` y `TMR_CNT_H`. | Latch sombra de `CNT_H` al leer `TMR_CNT_L`. |
| **Triestado interno rechazado en OpenLane 2** | Alta | Usar `inout` / `1'bz` dentro del núcleo digital rompe P&R con celdas `sky130_fd_sc_hd`. | Mantener señales separadas `gpio_in`, `gpio_out`, `gpio_oe` en `du8_top`; los buffers triestado viven únicamente en los pads `sky130_fd_io`. |
| **Latches involuntarios en Verilog** | Media | Asignaciones incompletas en bloques `always @(*)` del decodificador o FSM. | Asignación por defecto al inicio de cada bloque combinacional + revisión de logs de Yosys (`proc_dlatch`) en Etapa 8. |
| **Violaciones de *Hold* en SKY130A** | Media | Frecuencia baja (1 MHz) hace trivial el *setup*, pero el *hold* depende del sesgo de reloj (CTS) y es independiente de la frecuencia. | Confiar en la etapa de CTS y reparación de hold de OpenROAD en OpenLane 2, verificando esquinas `min/max` (`ff`/`ss`/`tt`). |
| **Padring / encapsulado vs integración Caravel** | Alta | Diseñar un padframe completo con ESD, anillo de potencia y sello de chip desde cero añade alta complejidad analógica/DRC. | Definir desde ya si el objetivo físico final será **macro endurecido + padring propio** o **integración dentro de Caravel (`user_project_wrapper`)**. |

---

## 11. Estimación razonada de complejidad

> [!NOTE]
> Siguiendo la Regla 12–13, **no se inventan cifras de área en $\mu\text{m}^2$, conteo exacto de celdas estándar, consumo ni $f_{\max}$**. Esos datos se medirán únicamente tras ejecutar Yosys (Etapa 8) y OpenLane 2 / OpenROAD (Etapa 9). Lo siguiente es un **conteo estructural exacto de elementos de estado (flip-flops)** derivado directamente de la arquitectura.

| Bloque | Elementos de estado (Flip-Flops) | Peso relativo | Observaciones |
|---|---|---|---|
| `ram.v` (64 × 8 bits) | **512 FFs** | ~68% | Mayor bloque secuencial; sin macro SRAM externa |
| `register_bank.v` (`R0–R7` + `ACC`) | **72 FFs** | ~10% | 9 registros × 8 bits |
| Registros internos CPU (`PC`, `IR`, `FLAGS`, `MAR`, `MDR`, `FSM`) | **46 FFs** | ~6% | `8 + 16 + 3 + 8 + 8 + 3` |
| `timer.v` (16b + `CMP` + `CTRL/STAT` + shadow + prescaler) | **~56 FFs** | ~7% | Incluye 8 FFs del latch sombra `CNT_H` |
| `pwm.v` (`CNT`, `PERIOD`, `DUTY`, `CTRL`, prescaler, `out`) | **~35 FFs** | ~5% | Compacto y sin glitches |
| `gpio.v` (`DIR`, `OUT`, sincronizador 2-FF `IN`) | **32 FFs** | ~4% | 16 FFs para sincronización segura de entradas |
| `rst_sync.v` | **2 FFs** | <1% | Liberación síncrona de reset |
| **Total estimado de Flip-Flops** | **~755 FFs** | **100%** | **Complejidad baja y controlada** |

- **Lógica combinacional principal**: ALU de 8 bits, decodificador de 16 opcodes, multiplexor de lectura de RAM (64×8) y Mask-ROM (256×16, cuyo tamaño sintetizado dependerá de la densidad del programa compilado).
- **Veredicto de viabilidad**: Un núcleo de ~755 FFs operando a 1 MHz (1000 ns de periodo) es **muy conservador y altamente viable** para un primer ASIC individual en `sky130_fd_sc_hd` con OpenLane 2.

---

## 12. Criterios de aceptación de DU8-SKY130 v1

Se distinguen explícitamente las fases de validación (Regla 13):

1. **Verificación funcional (Simulación RTL — Icarus Verilog / GTKWave)**:
   - `tb_alu.v`: 100% de las 10 operaciones verificadas, incluyendo casos borde (`00h`, `FFh`, desbordamiento, préstamo, banderas `Z, C, N`).
   - Testbenches unitarios aprobados para `register_bank`, `program_counter`, `ram`, `rom`, `gpio`, `timer`, `pwm`.
   - `tb_cpu.v` y `tb_du8.v`: ejecución verificada de las 16 instrucciones, el primer programa de prueba (`R0 = 1Eh`, `ACC = 1Eh`), programas de contador, suma acumulativa, saltos condicionales, lectura/escritura GPIO, desbordamiento/comparación de Timer y generación PWM (frecuencia y duty medidos en simulación).
   - Pruebas de reset (inicial y en medio de ejecución), acceso a direcciones no asignadas (`40h–EFh`) y registros reservados (`9h–Fh`).
2. **Síntesis lógica (Yosys — `sky130_fd_sc_hd`)**:
   - Síntesis completada sin errores ni *latches* involuntarios.
   - Sin buses triestado internos ni lazos combinacionales.
   - Reporte real de celdas, flip-flops y área lógica archivado en `physical_design/reports/`.
3. **Implementación física (OpenLane 2 / OpenROAD — SKY130A)**:
   - Floorplan, placement, CTS y routing completados sin errores de enrutamiento ni antenas sin reparar.
   - STA limpio en todas las esquinas configuradas (setup y hold positivos a 1 MHz).
4. **Verificación física (Magic / Netgen / KLayout)**:
   - **DRC**: 0 violaciones en Magic/KLayout.
   - **LVS**: correspondencia exacta (netlist vs layout extraído) en Netgen.
   - **GDSII** generado e inspeccionado.
5. **Fabricación y validación experimental (Etapa 10)**:
   - Solo tras fabricación real y pruebas en PCB se declarará el chip funcionalmente validado en silicio.

---

## Registro de Decisiones Arquitectónicas Pendientes de Aprobación (ADR-001)

Por favor revisa y confirma (o modifica) las siguientes **8 decisiones** antes de inicializar el repositorio `DU8_SKY130/` y comenzar la **Etapa 2 (ALU de 8 bits + testbench)**:

- **D1 (`ACC` + `R0–R7`)**: ¿Aprobamos campos de registro de **4 bits** (`0h–7h` = `R0–R7`, `8h` = `ACC`, `9h–Fh` reservados) para soportar `ADD R0, R1` y `MOV ACC, R0` sin ambigüedad?
- **D2 (`INC` y `DEC` en la ALU)**: ¿Mantenemos las 10 operaciones en `alu.v` (probadas en `tb_alu.v`) dejando `INC`/`DEC` reservadas en el ISA v1 de 16 opcodes (Opción A), o las exponemos como sub-opcodes dentro de `NOT` (Opción B)?
- **D3 (Mapa de periféricos)**: ¿Expandimos el mapa de periféricos a **12 registros (`F0h–FBh`)** para separar `TMR_CTRL`/`TMR_STATUS` y añadir `PWM_PERIOD` programable (Opción A, recomendada), o mantenemos **10 registros estrictos (`F0h–F9h`)** fusionando `TMR_CSR` y fijando el periodo PWM en 256 ciclos (Opción B)?
- **D4 (Implementación física de la ROM)**: ¿Confirmamos **Mask-ROM sintetizable** (`case(addr)` generada desde `.hex`) para DU8 v1?
- **D5 (Convención de `FLAGS` y saltos)**: ¿Confirmamos mantener solo `JMP`/`JZ`/`JNZ` en v1, actualizar `FLAGS` únicamente en instrucciones ALU + `CMP`, y usar `C = 1` como acarreo en `ADD` y como préstamo (*borrow*, `A < B`) en `SUB`/`CMP`?
- **D6 (Direccionamiento de memoria)**: ¿Confirmamos direccionamiento **directo de 8 bits** para `LD Rd, addr8` y `ST Rs, addr8`?
- **D7 (Estados de la FSM)**: ¿Preferimos **6 estados** absorbiendo `BRANCH` en `EXECUTE` (Opción A, recomendada) o **7 estados** manteniendo `BRANCH` independiente (Opción B)?
- **D8 (Interfaz de pines y plataforma física)**: ¿Confirmamos `du8_top` con `gpio_in/out/oe` separados + sincronizador 2-FF + pin de salida `halted` opcional? Adicionalmente, para las Etapas 9–10, ¿el objetivo físico será un **macro standalone con padring propio** o **integración en Caravel**?
