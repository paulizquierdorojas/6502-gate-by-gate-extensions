; =============================================================================
; Sine Rollscroll Raster-IRQ Demo ($0300 - $04FF)
; Target: 6502 @ 13.5 MHz (ca65 syntax)
; =============================================================================

IRQVEC          = $0280         ; 2-byte indirect IRQ vector in upper page 2
LINE_IDX        = $03FE         ; Current table index within the active frame
PHASE_IDX       = $03FF         ; Frame start phase index (animates the wave)

SOFTSCROLL      = $8040         ; Softscroll control register
ROLLSCROLL      = $8041         ; Rollscroll control & X MSB (bit 7 = X en, bit 4 = X MSB)
ROLLSCROLL_X    = $8042         ; Rollscroll X offset low byte [0..255]

RASTER_CTRL     = $8050         ; Raster IRQ control/status (bit 7 = W1C ack, bit 0 = en)
RASTER_ROW      = $8051         ; Raster IRQ target line [0..255]
RASTER_CUR      = $8052         ; Current logical raster line (read-only)

SIN_LOW         = $0400         ; 128-byte sine table: X low byte
SIN_HIGH        = $0480         ; 128-byte sine table: bit 4 mask ($00 or $10)

START_IRQ_LINE  = 19            ; $13: fires at end of line 19 to configure line 20
END_IRQ_LINE    = 159           ; $9F: fires at end of line 159 to stop wave at line 160

; =============================================================================
; Setup Routine ($0300)
; =============================================================================
        .segment "CODE"

start:
        sei                     ; Disable interrupts during vector setup

        lda #$00                ; Reset phase and line indices
        sta PHASE_IDX
        sta LINE_IDX

        sta SOFTSCROLL          ; Ensure softscroll and rollscroll are off initially
        sta ROLLSCROLL

        lda #<raster_isr        ; Install raster_isr handler address into IRQVEC ($0280/$0281)
        sta IRQVEC
        lda #>raster_isr
        sta IRQVEC+1

        lda #START_IRQ_LINE     ; Set first raster IRQ at line 19 ($13)
        sta RASTER_ROW
        lda #$01                ; Enable raster IRQ
        sta RASTER_CTRL

        cli                     ; Enable interrupts
        rts                     ; Return cleanly to the monitor prompt

; =============================================================================
; Raster Interrupt Service Routine ($0327)
;  effect is applied within the lines 20..159
; =============================================================================
raster_isr:
        pha                     ; Save A and X on stack
        txa
        pha

        lda #$81                ; Acknowledge pending IRQ (bit 7) and keep enabled (bit 0)
        sta RASTER_CTRL

        lda RASTER_CUR          ; Check current logical raster line
        cmp #END_IRQ_LINE       ; Reached line 159 ($9F)?
        beq end_wave            ; Yes -> disable rollscroll for lower screen

        clc                     ; Schedule next IRQ for current line + 1
        adc #$01
        sta RASTER_ROW

        lda LINE_IDX            ; Load current sine index and wrap to [0..127]
        and #$7F
        tax

        lda SIN_LOW,x           ; Set X scroll low byte for the upcoming line
        sta ROLLSCROLL_X

        lda SIN_HIGH,x          ; Load bit 4 mask ($00 or $10)
        ora #$80                ; Set bit 7 to enable horizontal rollscroll
        sta ROLLSCROLL

        inc LINE_IDX            ; Advance table index for next scanline

        pla                     ; Restore X and A
        tax
        pla
        rti

end_wave:
        lda #$00                ; Turn off rollscroll from line 160 onwards
        sta ROLLSCROLL

        inc PHASE_IDX           ; Advance wave animation phase for next frame
        lda PHASE_IDX           ; Copy new frame phase to line index
        sta LINE_IDX

        lda #START_IRQ_LINE     ; Reset next IRQ target back to line 19 ($13)
        sta RASTER_ROW

        pla                     ; Restore X and A
        tax
        pla
        rti

; =============================================================================
; Sine Lookup Tables ($0400 - $04FF)
; 128 samples, amplitude +/- 40 px -> [280..319] and [0..39] modulo 320
; =============================================================================
        .segment "RODATA"

sin_low_table:
        .byte $00,$02,$04,$06,$08,$0A,$0C,$0D, $0F,$11,$13,$15,$16,$18,$19,$1B
        .byte $1C,$1E,$1F,$20,$21,$22,$23,$24, $25,$26,$26,$27,$27,$27,$27,$27
        .byte $27,$27,$27,$27,$27,$27,$26,$26, $25,$24,$23,$22,$21,$20,$1F,$1E
        .byte $1C,$1B,$19,$18,$16,$15,$13,$11, $0F,$0D,$0C,$0A,$08,$06,$04,$02
        .byte $00,$3E,$3C,$3A,$38,$36,$34,$33, $31,$2F,$2D,$2B,$2A,$28,$27,$25
        .byte $24,$22,$21,$20,$1F,$1E,$1D,$1C, $1B,$1A,$1A,$19,$19,$18,$18,$18
        .byte $18,$18,$18,$18,$19,$19,$1A,$1A, $1B,$1C,$1D,$1E,$1F,$20,$21,$22
        .byte $24,$25,$27,$28,$2A,$2B,$2D,$2F, $31,$33,$34,$36,$38,$3A,$3C,$3E


sin_high_table:
        .byte $00,$00,$00,$00,$00,$00,$00,$00, $00,$00,$00,$00,$00,$00,$00,$00
        .byte $00,$00,$00,$00,$00,$00,$00,$00, $00,$00,$00,$00,$00,$00,$00,$00
        .byte $00,$00,$00,$00,$00,$00,$00,$00, $00,$00,$00,$00,$00,$00,$00,$00
        .byte $00,$00,$00,$00,$00,$00,$00,$00, $00,$00,$00,$00,$00,$00,$00,$00
        .byte $00,$10,$10,$10,$10,$10,$10,$10, $10,$10,$10,$10,$10,$10,$10,$10
        .byte $10,$10,$10,$10,$10,$10,$10,$10, $10,$10,$10,$10,$10,$10,$10,$10
        .byte $10,$10,$10,$10,$10,$10,$10,$10, $10,$10,$10,$10,$10,$10,$10,$10
        .byte $10,$10,$10,$10,$10,$10,$10,$10, $10,$10,$10,$10,$10,$10,$10,$10
