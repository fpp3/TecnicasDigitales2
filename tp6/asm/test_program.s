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
