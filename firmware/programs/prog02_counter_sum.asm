; Programa 02 — Contador, suma acumulativa (1..10 = 55 = 37h), CMP, JNZ y RAM
LDI R0, 1       ; contador i = 1
LDI R1, 0       ; suma acumulada = 0
LDI R2, 1       ; incremento = 1
LDI R3, 11      ; limite = 11
loop:
ADD R1, R0      ; suma += i
ADD R0, R2      ; i += 1
CMP R0, R3      ; comparar i con 11
JNZ loop        ; repetir mientras i != 11
ST  R1, 0x20    ; guardar 55 (37h) en RAM[20h]
LD  ACC, 0x20   ; cargar ACC desde RAM[20h]
HALT
