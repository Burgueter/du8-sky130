// ============================================================================
// Archivo      : rtl/du8_defs.vh
// Proyecto     : DU8-SKY130 (Microcontrolador propio de 8 bits - SKY130A)
// Descripción  : Definiciones globales compartidas (opcodes, ALU, registros,
//                mapa de memoria/periféricos y estados FSM).
// Estándar     : Verilog-2001 (compatible con Icarus Verilog, Yosys, OpenLane 2)
// Referencia   : ADR-001 (Arquitectura DU8 v1 congelada)
// ============================================================================

`ifndef DU8_DEFS_VH
`define DU8_DEFS_VH

// ----------------------------------------------------------------------------
// 1. Opcodes del conjunto de instrucciones (IR[15:12] - 4 bits, 16 opcodes)
// ----------------------------------------------------------------------------
`define OP_NOP      4'h0
`define OP_LDI      4'h1
`define OP_MOV      4'h2
`define OP_ADD      4'h3
`define OP_SUB      4'h4
`define OP_AND      4'h5
`define OP_OR       4'h6
`define OP_XOR      4'h7
`define OP_NOT      4'h8
`define OP_CMP      4'h9
`define OP_LD       4'hA
`define OP_ST       4'hB
`define OP_JMP      4'hC
`define OP_JZ       4'hD
`define OP_JNZ      4'hE
`define OP_HALT     4'hF

// ----------------------------------------------------------------------------
// 2. Direcciones de registros (4 bits: R0-R7 y ACC; 9h-Fh reservados)
// ----------------------------------------------------------------------------
`define REG_R0      4'h0
`define REG_R1      4'h1
`define REG_R2      4'h2
`define REG_R3      4'h3
`define REG_R4      4'h4
`define REG_R5      4'h5
`define REG_R6      4'h6
`define REG_R7      4'h7
`define REG_ACC     4'h8

// ----------------------------------------------------------------------------
// 3. Códigos de operación de la ALU (4 bits - 10 operaciones en DU8 v1)
// ----------------------------------------------------------------------------
`define ALU_ADD     4'd0    // result = a + b       (C = carry out)
`define ALU_SUB     4'd1    // result = a - b       (C = borrow: a < b)
`define ALU_AND     4'd2    // result = a & b       (C = 0)
`define ALU_OR      4'd3    // result = a | b       (C = 0)
`define ALU_XOR     4'd4    // result = a ^ b       (C = 0)
`define ALU_NOT     4'd5    // result = ~a          (C = 0)
`define ALU_INC     4'd6    // result = a + 1       (C = carry out)
`define ALU_DEC     4'd7    // result = a - 1       (C = borrow: a == 0)
`define ALU_CMP     4'd8    // result = a - b       (C = borrow: a < b)
`define ALU_PASS    4'd9    // result = a           (C = 0)

// ----------------------------------------------------------------------------
// 4. Mapa de memoria de datos y registros periféricos (MMIO - 8 bits)
// ----------------------------------------------------------------------------
`define ADDR_RAM_BASE   8'h00
`define ADDR_RAM_END    8'h3F

`define ADDR_GPIO_DIR   8'hF0
`define ADDR_GPIO_OUT   8'hF1
`define ADDR_GPIO_IN    8'hF2

`define ADDR_TMR_CTRL   8'hF3
`define ADDR_TMR_STATUS 8'hF4
`define ADDR_TMR_CNT_L  8'hF5
`define ADDR_TMR_CNT_H  8'hF6
`define ADDR_TMR_CMP_L  8'hF7
`define ADDR_TMR_CMP_H  8'hF8

`define ADDR_PWM_CTRL   8'hF9
`define ADDR_PWM_PERIOD 8'hFA
`define ADDR_PWM_DUTY   8'hFB

// ----------------------------------------------------------------------------
// 5. Estados de la FSM de la CPU (3 bits - 6 estados, ADR-001 D7)
// ----------------------------------------------------------------------------
`define FSM_FETCH       3'd0
`define FSM_DECODE      3'd1
`define FSM_EXECUTE     3'd2
`define FSM_MEM_READ    3'd3
`define FSM_MEM_WRITE   3'd4
`define FSM_HALT        3'd5

`endif // DU8_DEFS_VH
