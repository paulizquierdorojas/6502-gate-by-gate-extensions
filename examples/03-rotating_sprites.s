; ==============================================================================
; 03-rotating_sprites.s
; Demo program for the 03-sprites hardware extension.
; Moves all 32 sprites along a circular 128-step path on the screen.
;
; Note: Sprite pattern data ($9000-$93FF) must be loaded separately before
; running this program.
; ==============================================================================

REG_BASE     = $8D00            ; Sprite hardware registers ($8D00-$8D7F)

            .segment "CODE"

            JMP MAIN_INIT       ; Jump over local variables to entry point

; --- Local variables ---
ROT_POINTER: .BYTE $00          ; Current rotation offset (0-127)

MAIN_INIT:
            ; --- One-time sprite initialization (pointer, attributes, position) ---
            LDA #$00
            STA ROT_POINTER
INIT_LOOP:
            ASL A
            ASL A               ; Multiply sprite index by 4 (register offset)
            TAX                 ; X = hardware register offset ($00, $04 ... $7C)
            LDA ROT_POINTER     ; Current sprite index (0-31)
            STA REG_BASE,X      ; Byte +0: Sprite pattern pointer (0-31)
            AND #$0F            ; Mask lower 4 bits for color index (0-15)
            ORA #$A0            ; Byte +1: Enable=1 (bit 7), InBorder=1 (bit 5) + color
            ORA XHI_BASE,X      ;          Combine with 9th bit of initial X position
            STA REG_BASE+1,X
            LDA XLOW_BASE,X
            STA REG_BASE+2,X    ; Byte +2: Initial X position (low byte)
            LDA Y_BASE,X
            STA REG_BASE+3,X    ; Byte +3: Initial Y position
            INC ROT_POINTER
            LDA ROT_POINTER
            CMP #$20            ; All 32 sprites initialized?
            BNE INIT_LOOP
            LDA #$00
            STA ROT_POINTER     ; Reset rotation offset to 0

MAIN_LOOP:
             ; --- 16-bit delay loop to control animation speed ---
            LDY #$00
DELAY_2:    LDX #$00
DELAY_1:    DEX
            BNE DELAY_1
            DEY
            BNE DELAY_2

            ; --- Update positions for all 32 sprites ---
            LDX #$00            ; X = sprite index (0-31)
SPRITE_LOOP:
            ; Calculate lookup table index: ((sprite_index * 4) + ROT_POINTER) & $7F
            TXA
            ASL A
            ASL A
            TAX                 ; X = hardware register offset (sprite_index * 4)
            CLC
            ADC ROT_POINTER     ; Add current rotation step
            AND #%01111111      ; Wrap around 128-entry circle table
            TAY                 ; Y = table lookup index (0-127)

            ; --- Update Y coordinate ($8D03 + X) ---
            LDA Y_BASE,Y
            STA REG_BASE+3,X

            ; --- Update X high bit (bit 4 in $8D01 + X) ---
            LDA REG_BASE+1,X    ; Read current sprite attribute register
            AND #%11101111      ; Clear bit 4 (MSB X)
            ORA XHI_BASE,Y      ; Set bit 4 ($10) if X > 255, otherwise $00
            STA REG_BASE+1,X    ; Write back updated attribute register

            ; --- Update X low byte ($8D02 + X) ---
            LDA XLOW_BASE,Y
            STA REG_BASE+2,X

            ; --- Advance to next sprite ---
            TXA                 ; Restore sprite index from register offset (X / 4)
            LSR A
            LSR A
            TAX
            INX                 ; Next sprite
            CPX #$20            ; All 32 sprites updated?
            BNE SPRITE_LOOP

            ; --- Advance rotation angle and repeat ---
            INC ROT_POINTER
            JMP MAIN_LOOP

; ==============================================================================
; Precalculated circular path lookup tables (page-aligned at $0400)
; 128 steps around center (188, 128) with radius (152, 92)
; ==============================================================================
            .segment "RODATA"

XLOW_BASE:
            .BYTE $BC, $C3, $CB, $D2, $DA, $E1, $E8, $EF
            .BYTE $F6, $FD, $04, $0A, $10, $17, $1C, $22
            .BYTE $27, $2D, $31, $36, $3A, $3E, $42, $45
            .BYTE $48, $4B, $4D, $4F, $51, $52, $53, $54
            .BYTE $54, $54, $53, $52, $51, $4F, $4D, $4B
            .BYTE $48, $45, $42, $3E, $3A, $36, $31, $2D
            .BYTE $27, $22, $1C, $17, $10, $0A, $04, $FD
            .BYTE $F6, $EF, $E8, $E1, $DA, $D2, $CB, $C3
            .BYTE $BC, $B5, $AD, $A6, $9E, $97, $90, $89
            .BYTE $82, $7B, $74, $6E, $68, $61, $5C, $56
            .BYTE $51, $4B, $47, $42, $3E, $3A, $36, $33
            .BYTE $30, $2D, $2B, $29, $27, $26, $25, $24
            .BYTE $24, $24, $25, $26, $27, $29, $2B, $2D
            .BYTE $30, $33, $36, $3A, $3E, $42, $47, $4B
            .BYTE $51, $56, $5C, $61, $68, $6E, $74, $7B
            .BYTE $82, $89, $90, $97, $9E, $A6, $AD, $B5

XHI_BASE:
            .BYTE $00, $00, $00, $00, $00, $00, $00, $00
            .BYTE $00, $00, $10, $10, $10, $10, $10, $10
            .BYTE $10, $10, $10, $10, $10, $10, $10, $10
            .BYTE $10, $10, $10, $10, $10, $10, $10, $10
            .BYTE $10, $10, $10, $10, $10, $10, $10, $10
            .BYTE $10, $10, $10, $10, $10, $10, $10, $10
            .BYTE $10, $10, $10, $10, $10, $10, $10, $00
            .BYTE $00, $00, $00, $00, $00, $00, $00, $00
            .BYTE $00, $00, $00, $00, $00, $00, $00, $00
            .BYTE $00, $00, $00, $00, $00, $00, $00, $00
            .BYTE $00, $00, $00, $00, $00, $00, $00, $00
            .BYTE $00, $00, $00, $00, $00, $00, $00, $00
            .BYTE $00, $00, $00, $00, $00, $00, $00, $00
            .BYTE $00, $00, $00, $00, $00, $00, $00, $00
            .BYTE $00, $00, $00, $00, $00, $00, $00, $00
            .BYTE $00, $00, $00, $00, $00, $00, $00, $00

Y_BASE:
            .BYTE $24, $24, $24, $25, $26, $27, $28, $29
            .BYTE $2B, $2D, $2F, $31, $34, $36, $39, $3C
            .BYTE $3F, $42, $46, $49, $4D, $51, $55, $59
            .BYTE $5D, $61, $65, $6A, $6E, $73, $77, $7B
            .BYTE $80, $85, $89, $8D, $92, $96, $9B, $9F
            .BYTE $A3, $A7, $AB, $AF, $B3, $B7, $BA, $BE
            .BYTE $C1, $C4, $C7, $CA, $CC, $CF, $D1, $D3
            .BYTE $D5, $D7, $D8, $D9, $DA, $DB, $DC, $DC
            .BYTE $DC, $DC, $DC, $DB, $DA, $D9, $D8, $D7
            .BYTE $D5, $D3, $D1, $CF, $CC, $CA, $C7, $C4
            .BYTE $C1, $BE, $BA, $B7, $B3, $AF, $AB, $A7
            .BYTE $A3, $9F, $9B, $96, $92, $8D, $89, $85
            .BYTE $80, $7B, $77, $73, $6E, $6A, $65, $61
            .BYTE $5D, $59, $55, $51, $4D, $49, $46, $42
            .BYTE $3F, $3C, $39, $36, $34, $31, $2F, $2D
            .BYTE $2B, $29, $28, $27, $26, $25, $24, $24
