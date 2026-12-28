; Programa 01 — Primer programa de prueba oficial (Sec. 14)
; Resultado esperado: R0 = 30 (1Eh), ACC = 30 (1Eh)
LDI R0, 10
LDI R1, 20
ADD R0, R1
MOV ACC, R0
HALT
