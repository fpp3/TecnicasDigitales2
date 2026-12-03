#!/usr/bin/env python3
"""
arm_disasm_filter.py
Dynamic GTKWave Translate Filter Process for ARMv4 Instr[31:0].

Usage in GTKWave:
  1. Select signal 'Instr[31:0]' (set Data Format -> Hexadecimal)
  2. Right click -> Data Format -> Translate Filter Process -> Enable and Select
  3. Add and select this executable script: asm/arm_disasm_filter.py
"""

import sys

COND_NAMES = {
    0x0: 'EQ', 0x1: 'NE', 0x2: 'CS', 0x3: 'CC',
    0x4: 'MI', 0x5: 'PL', 0x6: 'VS', 0x7: 'VC',
    0x8: 'HI', 0x9: 'LS', 0xA: 'GE', 0xB: 'LT',
    0xC: 'GT', 0xD: 'LE', 0xE: '',   0xF: 'NV'
}

CMD_NAMES = {
    0x0: 'AND', 0x1: 'EOR', 0x2: 'SUB', 0x3: 'RSB',
    0x4: 'ADD', 0x5: 'ADC', 0x6: 'SBC', 0x7: 'RSC',
    0x8: 'TST', 0x9: 'TEQ', 0xA: 'CMP', 0xB: 'CMN',
    0xC: 'ORR', 0xD: 'MOV', 0xE: 'BIC', 0xF: 'MVN'
}

SHIFT_NAMES = {0: 'LSL', 1: 'LSR', 2: 'ASR', 3: 'ROR'}


def ror32(val: int, amount: int) -> int:
    amount &= 31
    if amount == 0:
        return val & 0xFFFFFFFF
    return ((val >> amount) | (val << (32 - amount))) & 0xFFFFFFFF


def decode_arm(instr: int) -> str:
    cond = (instr >> 28) & 0xF
    op = (instr >> 26) & 0x3
    cond_str = COND_NAMES.get(cond, '?')

    if op == 0b00:
        # Data Processing
        I = (instr >> 25) & 0x1
        cmd = (instr >> 21) & 0xF
        S = (instr >> 20) & 0x1
        rn = (instr >> 16) & 0xF
        rd = (instr >> 12) & 0xF
        mnemonic = CMD_NAMES.get(cmd, f'CMD{cmd}')

        # Test/Compare instructions don't print Rd and always set S
        is_test = cmd in (0x8, 0x9, 0xA, 0xB)
        is_mov = cmd in (0xD, 0xF)
        s_str = '' if is_test else ('S' if S else '')

        if I:
            rot = (instr >> 8) & 0xF
            imm8 = instr & 0xFF
            imm = ror32(imm8, rot * 2)
            src2_str = f'#{imm}'
        else:
            rm = instr & 0xF
            sh_bit4 = (instr >> 4) & 0x1
            if sh_bit4 == 0:
                shamt5 = (instr >> 7) & 0x1F
                sh = (instr >> 5) & 0x3
                if shamt5 == 0 and sh == 0:
                    src2_str = f'R{rm}'
                else:
                    sh_name = SHIFT_NAMES[sh]
                    src2_str = f'R{rm}, {sh_name} #{shamt5}'
            else:
                rs = (instr >> 8) & 0xF
                sh = (instr >> 5) & 0x3
                sh_name = SHIFT_NAMES[sh]
                src2_str = f'R{rm}, {sh_name} R{rs}'

        if is_test:
            return f'{mnemonic}{cond_str} R{rn}, {src2_str}'
        elif is_mov:
            return f'{mnemonic}{cond_str}{s_str} R{rd}, {src2_str}'
        else:
            return f'{mnemonic}{cond_str}{s_str} R{rd}, R{rn}, {src2_str}'

    elif op == 0b01:
        # Load / Store
        L = (instr >> 20) & 0x1
        U = (instr >> 23) & 0x1
        rn = (instr >> 16) & 0xF
        rd = (instr >> 12) & 0xF
        imm12 = instr & 0xFFF
        mnemonic = 'LDR' if L else 'STR'
        sign = '' if U else '-'
        if imm12 == 0:
            return f'{mnemonic}{cond_str} R{rd}, [R{rn}]'
        return f'{mnemonic}{cond_str} R{rd}, [R{rn}, #{sign}{imm12}]'

    elif op == 0b10:
        # Branch
        bit25 = (instr >> 25) & 0x1
        if bit25:
            L = (instr >> 24) & 0x1
            imm24 = instr & 0xFFFFFF
            if imm24 & 0x800000:
                imm24 -= 0x1000000
            offset = (imm24 << 2) + 8
            mnemonic = 'BL' if L else 'B'
            sign = '+' if offset >= 0 else '-'
            return f'{mnemonic}{cond_str} PC{sign}{abs(offset)}'

    return f'0x{instr:08X}'


def main():
    while True:
        line = sys.stdin.readline()
        if not line:
            break
        val = line.strip()
        if not val:
            continue
        low = val.lower()
        if 'x' in low:
            out = 'UNDEF'
        elif 'z' in low:
            out = 'HiZ'
        else:
            try:
                if low.startswith('0x'):
                    instr = int(low, 16)
                else:
                    instr = int(low, 16)
                out = decode_arm(instr)
            except ValueError:
                out = val
        sys.stdout.write(out + '\n')
        sys.stdout.flush()


if __name__ == '__main__':
    main()
