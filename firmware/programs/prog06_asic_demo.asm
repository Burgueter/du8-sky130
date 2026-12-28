; Programa 06 — Firmware ASIC Mask-ROM completo para síntesis y validación
; Ejercita CPU (ALU, saltos), RAM, GPIO (lectura/escritura), Timer 16-bit y PWM.
; Lee GPIO[7:4] como duty inicial (enmascarado), espera un pulso de Timer y
; genera PWM en GPIO0 reflejando estado en GPIO[3:1].
LDI R0, 0x0F        ; GPIO[3:0] salidas, GPIO[7:4] entradas
ST  R0, GPIO_DIR
LD  R1, GPIO_IN     ; leer pines externos
LDI R2, 0x0F
AND R1, R2          ; limitar valor inicial
ST  R1, 0x00        ; guardar en RAM[00h]

; Configurar Timer 16-bit: CMP = 0x0010, EN=1, AUTO_RLD=1, PRE=/1
LDI R0, 0x10
ST  R0, TMR_CMP_L
LDI R0, 0x00
ST  R0, TMR_CMP_H
LDI R0, 0x05
ST  R0, TMR_CTRL

; Esperar coincidencia CMPF
LDI R3, 0x02
wait_cmp:
LD  R4, TMR_STATUS
AND R4, R3
JZ  wait_cmp
ST  R3, TMR_STATUS  ; limpiar CMPF W1C

; Leer CNT_L y CNT_H (ejercita latch sombra) y guardar en RAM
LD  R5, TMR_CNT_L
LD  R6, TMR_CNT_H
ST  R5, 0x01
ST  R6, 0x02

; Activar PWM en GPIO0: PERIOD=19 (20 ciclos = 50 kHz @ 1MHz), DUTY=10 (50%)
LDI R0, 19
ST  R0, PWM_PERIOD
LDI R0, 10
ST  R0, PWM_DUTY
LDI R0, 1
ST  R0, PWM_CTRL

; Reflejar resultado en GPIO[3:1] y ACC
LD  R7, 0x00
LDI R0, 0x0A
XOR R7, R0
ST  R7, GPIO_OUT
MOV ACC, R7
HALT
