#!/usr/bin/env python3
"""
Ensamblador oficial para el microcontrolador DU8-SKY130 v1 (ISA original 16-bit).

Uso:
    python3 firmware/assembler/du8_asm.py entrada.asm -o salida.hex [--vh rtl/rom_contents.vh]

Genera:
    - Archivo .hex de 256 palabras de 16 bits (relleno con F000 = HALT) para $readmemh.
    - Opcionalmente (--vh) archivo Verilog case(addr) sintetizable para Mask-ROM ASIC.
"""

import argparse
import re
import sys

OPCODES = {
    "NOP":  0x0,
    "LDI":  0x1,
    "MOV":  0x2,
    "ADD":  0x3,
    "SUB":  0x4,
    "AND":  0x5,
    "OR":   0x6,
    "XOR":  0x7,
    "NOT":  0x8,
    "CMP":  0x9,
    "LD":   0xA,
    "ST":   0xB,
    "JMP":  0xC,
    "JZ":   0xD,
    "JNZ":  0xE,
    "HALT": 0xF,
}

REGS = {
    "R0": 0x0, "R1": 0x1, "R2": 0x2, "R3": 0x3,
    "R4": 0x4, "R5": 0x5, "R6": 0x6, "R7": 0x7,
    "ACC": 0x8,
}

SYMBOLS_BUILTIN = {
    "GPIO_DIR":   0xF0,
    "GPIO_OUT":   0xF1,
    "GPIO_IN":    0xF2,
    "TMR_CTRL":   0xF3,
    "TMR_STATUS": 0xF4,
    "TMR_CNT_L":  0xF5,
    "TMR_CNT_H":  0xF6,
    "TMR_CMP_L":  0xF7,
    "TMR_CMP_H":  0xF8,
    "PWM_CTRL":   0xF9,
    "PWM_PERIOD": 0xFA,
    "PWM_DUTY":   0xFB,
}


def parse_imm8(token: str, labels: dict, lineno: int) -> int:
    tok = token.strip()
    up = tok.upper()
    if up in labels:
        val = labels[up]
    elif up in SYMBOLS_BUILTIN:
        val = SYMBOLS_BUILTIN[up]
    elif re.fullmatch(r"0[xX][0-9a-fA-F]+", tok):
        val = int(tok, 16)
    elif re.fullmatch(r"[0-9a-fA-F]+[hH]", tok):
        val = int(tok[:-1], 16)
    elif re.fullmatch(r"0[bB][01_]+", tok):
        val = int(tok.replace("_", ""), 2)
    elif re.fullmatch(r"[0-9]+", tok):
        val = int(tok, 10)
    else:
        raise ValueError(f"Línea {lineno}: valor o etiqueta desconocida '{tok}'")

    if not (0 <= val <= 0xFF):
        raise ValueError(f"Línea {lineno}: valor fuera de rango 8 bits (0..255): {val}")
    return val


def parse_reg(token: str, lineno: int) -> int:
    up = token.strip().upper()
    if up not in REGS:
        raise ValueError(f"Línea {lineno}: registro inválido '{token}' (válidos: R0-R7, ACC)")
    return REGS[up]


def assemble(source_text: str):
    lines = source_text.splitlines()
    labels = {}
    parsed = []

    # Pasada 1: recolectar etiquetas e instrucciones
    pc = 0
    for lineno, raw in enumerate(lines, start=1):
        # Eliminar comentarios ';' o '#'
        line = re.split(r"[;#]", raw, maxsplit=1)[0].strip()
        if not line:
            continue

        while ":" in line:
            label, rest = line.split(":", 1)
            label_up = label.strip().upper()
            if not re.fullmatch(r"[A-Z_][A-Z0-9_]*", label_up):
                raise ValueError(f"Línea {lineno}: etiqueta inválida '{label}'")
            if label_up in labels:
                raise ValueError(f"Línea {lineno}: etiqueta duplicada '{label_up}'")
            labels[label_up] = pc
            line = rest.strip()

        if not line:
            continue

        if pc >= 256:
            raise ValueError(f"Línea {lineno}: el programa excede la ROM de 256 palabras")

        parsed.append((pc, lineno, line))
        pc += 1

    # Pasada 2: codificar palabras de 16 bits
    words = []
    for addr, lineno, line in parsed:
        parts = line.split(None, 1)
        mnem = parts[0].upper()
        if mnem not in OPCODES:
            raise ValueError(f"Línea {lineno}: instrucción desconocida '{mnem}'")
        op = OPCODES[mnem]
        ops = [x.strip() for x in parts[1].split(",")] if len(parts) > 1 else []

        if mnem in ("NOP", "HALT"):
            if ops:
                raise ValueError(f"Línea {lineno}: {mnem} no acepta operandos")
            word = (op << 12)
        elif mnem in ("LDI", "LD", "ST"):
            if len(ops) != 2:
                raise ValueError(f"Línea {lineno}: {mnem} requiere 2 operandos (reg, imm8/addr8)")
            reg = parse_reg(ops[0], lineno)
            imm = parse_imm8(ops[1], labels, lineno)
            word = (op << 12) | (reg << 8) | imm
        elif mnem in ("MOV", "ADD", "SUB", "AND", "OR", "XOR", "CMP"):
            if len(ops) != 2:
                raise ValueError(f"Línea {lineno}: {mnem} requiere 2 registros (Rd, Rs)")
            rd = parse_reg(ops[0], lineno)
            rs = parse_reg(ops[1], lineno)
            word = (op << 12) | (rd << 8) | (rs << 4)
        elif mnem == "NOT":
            if len(ops) != 1:
                raise ValueError(f"Línea {lineno}: NOT requiere 1 registro (Rd)")
            rd = parse_reg(ops[0], lineno)
            word = (op << 12) | (rd << 8)
        elif mnem in ("JMP", "JZ", "JNZ"):
            if len(ops) != 1:
                raise ValueError(f"Línea {lineno}: {mnem} requiere 1 dirección/etiqueta")
            target = parse_imm8(ops[0], labels, lineno)
            word = (op << 12) | target
        else:
            raise ValueError(f"Línea {lineno}: mnemónico no manejado '{mnem}'")

        words.append((addr, word, line))

    return words


def main():
    parser = argparse.ArgumentParser(description="Ensamblador DU8-SKY130 v1")
    parser.add_argument("input", help="Archivo fuente .asm")
    parser.add_argument("-o", "--output", required=True, help="Archivo de salida .hex (256 palabras)")
    parser.add_argument("--vh", help="Opcional: generar archivo Verilog case(addr) para Mask-ROM")
    args = parser.parse_args()

    with open(args.input, "r", encoding="utf-8") as f:
        src = f.read()

    words = assemble(src)

    # Escribir .hex completo de 256 palabras (relleno con F000 = HALT)
    rom_img = [0xF000] * 256
    for addr, word, _ in words:
        rom_img[addr] = word

    with open(args.output, "w", encoding="utf-8") as f:
        for w in rom_img:
            f.write(f"{w:04X}\n")

    if args.vh:
        with open(args.vh, "w", encoding="utf-8") as f:
            f.write("// Generado automáticamente por firmware/assembler/du8_asm.py\n")
            f.write(f"// Fuente: {args.input}\n")
            for addr, word, line in words:
                f.write(f"8'h{addr:02X}: rom_word = 16'h{word:04X}; // {line}\n")

    print(f"[DU8-ASM] OK: {args.input} -> {args.output} ({len(words)} instrucciones)")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"[DU8-ASM] ERROR: {exc}", file=sys.stderr)
        sys.exit(1)
