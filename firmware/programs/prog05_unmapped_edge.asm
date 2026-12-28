; Programa 05 — Estados límite: direcciones no asignadas y borde superior de RAM
LDI R0, 0x5A
ST  R0, 0x3F    ; ultima direccion valida de RAM
ST  R0, 0x40    ; direccion no asignada (escritura ignorada)
ST  R0, 0xFE    ; direccion reservada periféricos (escritura ignorada)
LD  R1, 0x40    ; debe leer 00h
LD  R2, 0xFE    ; debe leer 00h
LD  R3, 0x3F    ; debe conservar 5Ah
MOV ACC, R3
HALT
