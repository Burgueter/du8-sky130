; Programa 03 — Lectura y escritura GPIO
; Configura GPIO[3:0] salida, GPIO[7:4] entrada; lee entradas y escribe salida
LDI R0, 0x0F
ST  R0, GPIO_DIR
LD  R1, GPIO_IN
LDI R2, 0xF0
AND R1, R2      ; conserva nibble alto leido de pines 7:4
ST  R1, 0x05    ; guarda en RAM[05h]
LDI R3, 0x05
OR  R3, R1      ; combina nibble alto con patron 0x05
ST  R3, GPIO_OUT
MOV ACC, R3
HALT
