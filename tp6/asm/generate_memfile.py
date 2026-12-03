#!/usr/bin/env python3
"""
generate_memfile.py
Assembles ARM assembly test program into hexadecimal machine code for memfile.dat.
Target architecture: Single-Cycle ARM Processor (Harris & Harris, Chapter 7 enhanced)
Tecnicas Digitales 2 - UTN FRC
"""

import sys
import re
from pathlib import Path

COND_MAP = {
    'EQ': 0x0, 'NE': 0x1, 'CS': 0x2, 'CC': 0x3,
    'MI': 0x4, 'PL': 0x5, 'VS': 0x6, 'VC': 0x7,
    'HI': 0x8, 'LS': 0x9, 'GE': 0xA, 'LT': 0xB,
    'GT': 0xC, 'LE': 0xD, 'AL': 0xE, '': 0xE
}

CMD_MAP = {
    'AND': 0x0, 'EOR': 0x1, 'SUB': 0x2, 'RSB': 0x3,
    'ADD': 0x4, 'ADC': 0x5, 'SBC': 0x6, 'RSC': 0x7,
    'TST': 0x8, 'TEQ': 0x9, 'CMP': 0xA, 'CMN': 0xB,
    'ORR': 0xC, 'MOV': 0xD, 'BIC': 0xE, 'MVN': 0xF
}

SHIFT_MAP = {'LSL': 0, 'LSR': 1, 'ASR': 2, 'ROR': 3}

ASM_SOURCE = """
; ==============================================================================
; Test Program for Single-Cycle ARM Processor (Enhanced)
; Tecnicas Digitales 2 - TP6
;
; Compact test (~40 instructions, based on Harris & Harris Section 7.6.3):
;   1. Baseline: ADD, SUB, AND, ORR, SUBS, BEQ, BGE, ADDLT, STR, LDR, ADD R15, B
;   2. CMP:      immediate & register comparison + NoWrite check (R0 stays 0)
;   3. Shifter:  LSL, LSR, ASR, ROR
;   4. TST:      flag test (Z=0 and Z=1) + NoWrite check (R0 stays 0)
;   5. EOR:      bitwise XOR producing final value 7
;
; Success: writes 7 to mem[96] and 7 to mem[100] (0x64).
; Any taken error branch skips EOR (or runs with R6 != 7) and fails.
; ==============================================================================

MAIN:
    SUB   R0, R15, R15          ; R0 = 0
    ADD   R2, R0, #5            ; R2 = 5
    ADD   R3, R0, #12           ; R3 = 12
    SUB   R7, R3, #9            ; R7 = 3
    ORR   R4, R7, R2            ; R4 = 3 | 5 = 7
    AND   R5, R3, R4            ; R5 = 12 & 7 = 4
    ADD   R5, R5, R4            ; R5 = 4 + 7 = 11
    SUBS  R8, R5, R7            ; R8 = 11 - 3 = 8, set Flags (Z=0)
    BEQ   END                   ; shouldn't be taken
    SUBS  R8, R3, R4            ; R8 = 12 - 7 = 5
    BGE   AROUND                ; should be taken
    ADD   R5, R0, #0            ; should be skipped

AROUND:
    SUBS  R8, R7, R2            ; R8 = 3 - 5 = -2, set Flags (N=1)
    ADDLT R7, R5, #1            ; R7 = 11 + 1 = 12
    SUB   R7, R7, R2            ; R7 = 12 - 5 = 7
    STR   R7, [R3, #84]         ; mem[12+84] = 7 (mem[96] = 7)
    LDR   R2, [R0, #96]         ; R2 = mem[96] = 7
    ADD   R15, R15, R0          ; PC = PC + 8 (skips next)
    ADD   R2, R0, #14           ; shouldn't happen
    B     TEST_NEW              ; jump over skipped instructions
    ADD   R2, R0, #13           ; shouldn't happen
    ADD   R2, R0, #10           ; shouldn't happen

TEST_NEW:
    ; CMP (immediate & register; R0 must remain 0)
    CMP   R3, #5                ; 12 - 5 = 7 -> N=0, Z=0, C=1, V=0
    BLE   END                   ; shouldn't be taken
    CMP   R2, R7                ; 7 - 7 = 0 -> Z=1
    BNE   END                   ; shouldn't be taken

    ; Barrel Shifter (LSL, LSR, ASR, ROR)
    ADD   R6, R0, R2, LSL #1    ; R6 = 7 << 1 = 14
    ADD   R6, R0, R6, LSR #1    ; R6 = 14 >> 1 = 7
    SUB   R8, R0, #8            ; R8 = -8
    ADD   R8, R0, R8, ASR #1    ; R8 = -8 >>> 1 = -4
    ADD   R6, R6, R8            ; R6 = 7 + (-4) = 3
    ADD   R9, R0, #9            ; R9 = 9 (0b1001)
    ORRS  R10, R0, R9, ROR #1   ; R10 = 0x80000004, N=1 (bit 0 wraps to bit 31)
    BPL   END                   ; shouldn't be taken (R6=3 -> fail)

    ; TST (Z=0 & Z=1; R0 must remain 0)
    TST   R6, #2                ; 3 & 2 = 2 -> Z=0
    BEQ   END                   ; shouldn't be taken (R6=3 -> fail)
    TST   R6, #8                ; 3 & 8 = 0 -> Z=1
    BNE   END                   ; shouldn't be taken (R6=3 -> fail)

    ; EOR (computes final expected value 7)
    EOR   R6, R6, #4            ; R6 = 3 ^ 4 = 7

END:
    STR   R6, [R0, #100]        ; mem[100] = 7
"""

def assemble_inst(pc, line, labels):
    line = line.strip()
    m = re.match(r'^B(EQ|NE|CS|CC|MI|PL|VS|VC|HI|LS|GE|LT|GT|LE|AL)?\s+(\w+)$', line)
    if m:
        cond_str = m.group(1) or ''
        target = m.group(2)
        cond = COND_MAP[cond_str]
        target_addr = labels[target]
        imm24 = (target_addr - (pc + 8)) // 4
        return (cond << 28) | (0b1010 << 24) | (imm24 & 0xFFFFFF)

    m = re.match(r'^(LDR|STR)\s+R(\d+),\s*\[R(\d+),\s*#(\d+)\]$', line)
    if m:
        op, rd, rn, imm12 = m.group(1), int(m.group(2)), int(m.group(3)), int(m.group(4))
        cond = 0xE
        L = 1 if op == 'LDR' else 0
        return (cond << 28) | (0b01011000 << 20) | (L << 20) | (rn << 16) | (rd << 12) | (imm12 & 0xFFF)

    m = re.match(r'^(CMP|TST)\s+R(\d+),\s*#(\d+)$', line)
    if m:
        op, rn, imm8 = m.group(1), int(m.group(2)), int(m.group(3))
        cond = 0xE
        cmd = CMD_MAP[op]
        S = 1
        I = 1
        rd = 0
        return (cond << 28) | (I << 25) | (cmd << 21) | (S << 20) | (rn << 16) | (rd << 12) | (imm8 & 0xFFF)

    m = re.match(r'^(CMP|TST)\s+R(\d+),\s*R(\d+)(?:,\s*(LSL|LSR|ASR|ROR)\s*#(\d+))?$', line)
    if m:
        op, rn, rm = m.group(1), int(m.group(2)), int(m.group(3))
        sh_type = m.group(4)
        shamt = int(m.group(5)) if m.group(5) else 0
        cond = 0xE
        cmd = CMD_MAP[op]
        S = 1
        I = 0
        rd = 0
        sh_code = SHIFT_MAP[sh_type] if sh_type else 0
        src2 = (shamt << 7) | (sh_code << 5) | rm
        return (cond << 28) | (I << 25) | (cmd << 21) | (S << 20) | (rn << 16) | (rd << 12) | src2

    m = re.match(r'^([A-Z]+)\s+R(\d+),\s*R(\d+),\s*#(-?\d+)$', line)
    if m:
        inst, rd, rn, imm = m.group(1), int(m.group(2)), int(m.group(3)), int(m.group(4))
        cond = 0xE
        S = 0
        for c in ['EQ', 'NE', 'GE', 'LT', 'GT', 'LE']:
            if inst.endswith(c):
                cond = COND_MAP[c]
                inst = inst[:-len(c)]
                break
        if inst.endswith('S'):
            S = 1
            inst = inst[:-1]
        cmd = CMD_MAP[inst]
        I = 1
        imm8 = imm & 0xFF
        return (cond << 28) | (I << 25) | (cmd << 21) | (S << 20) | (rn << 16) | (rd << 12) | imm8

    m = re.match(r'^([A-Z]+)\s+R(\d+),\s*R(\d+),\s*R(\d+)(?:,\s*(LSL|LSR|ASR|ROR)\s*#(\d+))?$', line)
    if m:
        inst, rd, rn, rm = m.group(1), int(m.group(2)), int(m.group(3)), int(m.group(4))
        sh_type = m.group(5)
        shamt = int(m.group(6)) if m.group(6) else 0
        cond = 0xE
        S = 0
        for c in ['EQ', 'NE', 'GE', 'LT', 'GT', 'LE']:
            if inst.endswith(c):
                cond = COND_MAP[c]
                inst = inst[:-len(c)]
                break
        if inst.endswith('S'):
            S = 1
            inst = inst[:-1]
        cmd = CMD_MAP[inst]
        I = 0
        sh_code = SHIFT_MAP[sh_type] if sh_type else 0
        src2 = (shamt << 7) | (sh_code << 5) | rm
        return (cond << 28) | (I << 25) | (cmd << 21) | (S << 20) | (rn << 16) | (rd << 12) | src2

    raise ValueError(f'Unknown instruction at {pc:02x}: {line}')

def main():
    labels = {}
    instructions = []
    pc = 0

    for line in ASM_SOURCE.strip().split('\n'):
        line = line.strip()
        if not line or line.startswith(';'): continue
        if ';' in line: line = line[:line.index(';')].strip()
        if line.endswith(':'):
            labels[line[:-1]] = pc
        else:
            instructions.append((pc, line))
            pc += 4

    hex_output = []
    listing = []
    for pc, inst in instructions:
        machine_code = assemble_inst(pc, inst, labels)
        hex_output.append(f'{machine_code:08X}')
        listing.append(f'0x{pc:03X}  {machine_code:08X}    {inst}')

    asm_dir = Path(__file__).resolve().parent
    tb_dir = asm_dir.parent / 'tb'
    tb_memfile = tb_dir / 'memfile.dat'
    tb_filter = tb_dir / 'instr_filter.txt'
    test_prog = asm_dir / 'test_program.s'

    with open(tb_memfile, 'w') as f:
        for h in hex_output:
            f.write(h + '\n')

    with open(test_prog, 'w') as f:
        f.write(ASM_SOURCE.strip() + '\n')

    # Generate GTKWave Translate Filter File for Instr[31:0]
    seen_hex = set()
    filter_lines = [
        "# ==============================================================================",
        "# GTKWave Translate Filter File for ARM Instr[31:0]",
        "# Auto-generated by asm/generate_memfile.py",
        "#",
        "# Usage in GTKWave:",
        "#   1. Select signal 'Instr[31:0]' (set Data Format -> Hexadecimal)",
        "#   2. Right click -> Data Format -> Translate Filter File -> Enable and Select",
        "#   3. Add and select this file: tb/instr_filter.txt",
        "# ==============================================================================",
        "xxxxxxxx UNDEF",
        "zzzzzzzz HiZ",
    ]
    for (pc, inst), h in zip(instructions, hex_output):
        clean_inst = re.sub(r'\s+', ' ', inst).strip()
        if h not in seen_hex:
            seen_hex.add(h)
            filter_lines.append(f"{h} {clean_inst}")
            # Also add unpadded hex in case 'Remove Leading Zeros' is enabled in GTKWave
            short_h = h.lstrip('0') or '0'
            if short_h != h and short_h not in seen_hex:
                seen_hex.add(short_h)
                filter_lines.append(f"{short_h} {clean_inst}")

    with open(tb_filter, 'w') as f:
        f.write('\n'.join(filter_lines) + '\n')

    print(f'Successfully assembled {len(hex_output)} instructions into {tb_memfile}, {tb_filter}, and {test_prog}')
    print('Instruction sample:')
    for line in listing[:10]:
        print('  ' + line)
    print('  ...')
    for line in listing[-5:]:
        print('  ' + line)

if __name__ == '__main__':
    main()
