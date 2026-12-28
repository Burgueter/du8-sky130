; Programa 04 — Temporizador de 16 bits + Polling CMPF + PWM en GPIO0
; Configura Timer CMP=20 ciclos, espera CMPF, limpia W1C y lanza PWM 100kHz 40%
LDI R0, 0xFE
ST  R0, GPIO_DIR
LDI R0, 0x02
ST  R0, GPIO_OUT

LDI R0, 0x14    ; CMP_L = 20
ST  R0, TMR_CMP_L
LDI R0, 0x00    ; CMP_H = 0
ST  R0, TMR_CMP_H
LDI R0, 0x05    ; EN=1, AUTO_RLD=1, PRE=/1
ST  R0, TMR_CTRL

LDI R2, 0x02    ; mascara bit CMPF
wait_tmr:
LD  R1, TMR_STATUS
AND R1, R2
JZ  wait_tmr

LDI R0, 0x00
ST  R0, TMR_CTRL    ; detener Timer primero
ST  R2, TMR_STATUS  ; limpiar CMPF por W1C sin carrera con auto-reload
LD  R3, TMR_STATUS  ; leer status limpio (00h)
ST  R3, 0x00        ; guardar en RAM[00h]

; Configurar PWM en GPIO0: PERIOD=9 (10 ciclos), DUTY=4 (40%), EN=1, PRE=/1
LDI R0, 9
ST  R0, PWM_PERIOD
LDI R0, 4
ST  R0, PWM_DUTY
LDI R0, 1
ST  R0, PWM_CTRL

LDI R0, 0xAA
ST  R0, GPIO_OUT
MOV ACC, R0
HALT
