; =============================================================================
; MS BASIC Extension
; -----------------------------------------------------------------------------
; addding 7 graphic commands "CLS", "COL", "PLOT", "LINE", "RECT", "OVAL" and "ERASE"
; They are added to MS BASIC in the `token.s` file.
; =============================================================================

; variables
BOCOL   = $8030         ; border color
FGCOL   = $8031         ; foreground color
BGCOL   = $8032         ; background color
BITMAP  = $A000         ; the pixels                   8000 bytes 320*200 pixel = 40*200 bytes
COLORS  = $9C00         ; the two colors of each cell  1000 bytes  40* 25 cells each 8x8 pixel - high nibble background color and low nibble foreground color
ADDR    = $DE           ; an address, two bytes, for (ADDR),y
PX      = $0290         ; the pixel to plot: x, 0 to 319, two bytes
PY      = $0292         ; and y, 0 to 199
X0      = $0293         ; a line goes from (X0/Y0), x on two bytes...
Y0      = $0295
X1      = $0296         ; ...to (X1/Y1)
Y1      = $0298
DX      = $0299         ; how far x goes, two bytes: 0 or more
DY      = $029B         ; how far y goes, two bytes, as a number: 0 or less
SX      = $029D         ; which way x goes, two bytes: +1, or -1 ($FFFF)
SY      = $029F         ; which way y goes: +1, or -1 ($FF)
ERR     = $02A1         ; the error, two bytes
E2      = $02A3         ; twice the error, two bytes
; for the ellipse
CX_M    = $0293         ; Center X coordinate    (2 Bytes: $0293-$0294)
CY_M    = $0295         ; Center Y coordinate    (1 Byte:  $0295)
RX      = $0296         ; Radius X               (1 Byte:  $0296)
RY      = $0297         ; Radius Y               (1 Byte:  $0297)
X_V     = $0298         ; Current X offset       (2 Bytes: $0298-$0299)
Y_V     = $029A         ; Current Y offset       (2 Bytes: $029A-$029B)
RX2     = $029C         ; RX * RX                (3 Bytes: $029C-$029E)
RY2     = $029F         ; RY * RY                (3 Bytes: $029F-$02A1)
TWO_RX2 = $02A2         ; 2 * RX2                (3 Bytes: $02A2-$02A4)
TWO_RY2 = $02A5         ; 2 * RY2                (3 Bytes: $02A5-$02A7)
P_ERR   = $02A8         ; Decision parameter 'p' (3 Bytes: $02A8-$02AA)
PX_V    = $02AB         ; Term 'px'              (3 Bytes: $02AB-$02AD)
PY_V    = $02AE         ; Term 'py'              (3 Bytes: $02AE-$02B0)
T_TMP   = $02B1         ; 24-Bit Temp Register   (3 Bytes: $02B1-$02B3)
SQ_CPY  = $02B4         ; Safe storage for squaring routine shift-copy
FILLING = $02B5         ; 0 = outline only (OVAL), 1 = filled (DISC)
Y_TMP   = $02B6         ; used temporaryly for the y value during filling

; =============================================================================
; CLS - clear screen      optional parameter: 8bit value: HI  NIBBLE = background
;                                                         LOW NIBBLE = foreground
; =============================================================================
CLEARSCR:
        jsr CHRGOT
        beq no_param
        cmp #':'
        beq no_param
        jsr FRMNUM
        jsr CONINT
        jsr CHRGOT
        txa
        lsr
        lsr
        lsr
        lsr             ; div by 16
        sta BGCOL
        txa
        sta FGCOL
        jmp $C2F8
no_param:
        lda #$06
        sta BGCOL
        lda #$6E
        sta FGCOL
        jmp $C2F8

; =============================================================================
; COLOR - set colors      first parameter:   0 = foreground
;                                            1 = background
;                                            2 = foreground all
;                                            3 = background all
;                                            4 = border
;                         second parameter:  4bit value of the color
; =============================================================================
COLOR:
        jsr FRMNUM      ; get first input
        jsr CONINT      ; convert to interger (in X-Reg) -> error if < 0
        txa
        pha
        jsr CHKCOM      ; checks for a ',' -> ?SYNTAX ERROR if not
        jsr FRMNUM      ; get second input
        jsr CONINT      ; convert to interger (in X-Reg) -> error if < 0
        jsr CHRGOT
        pla
        tay
        txa
        and #%00001111
        cpy #$00
        beq col_fg
        dey
        beq col_bg
        dey
        beq col_fga
        dey
        beq col_bga
        dey
        beq col_bo
        jmp IQERR       ; error "?ILLEGAL QUANTITY ERROR"
        rts
col_fg: sta FGCOL
        rts
col_bg: sta BGCOL
        rts
col_fga:sta FGCOL
        lda #>COLORS
        sta ADDR+1
        ldx #4
        ldy #0
        sty ADDR
cfga_p: lda (ADDR),y
        and #%11110000
        ora FGCOL
        sta (ADDR),y
        iny
        bne cfga_p
        inc ADDR+1
        dex
        bne cfga_p
        rts
col_bga:sta BGCOL
        asl a
        asl a
        asl a
        asl a
        sta ERR
        lda #>COLORS
        sta ADDR+1
        ldx #4
        ldy #0
        sty ADDR
cbga_p: lda (ADDR),y
        and #%00001111
        ora ERR
        sta (ADDR),y
        iny
        bne cbga_p
        inc ADDR+1
        dex
        bne cbga_p
        rts
col_bo: STA BOCOL
        rts

; =============================================================================
; Validation subroutines   "check_x"; "check_y" and "get_and_validate_xy"
;                          Last gets in Y the index to the point in storage:
;                          0->PX/PY; 3->X0/Y0; 6->X1/Y1
; =============================================================================
check_x:                ; validates that x >= 0 & x < 320 - Input: A=LOW, X=HI  -> C=1 => NOT OK
        cpx #$01
        bcc valx_d      ; if <1 then ok                       -> C=0
        bne valx_d      ; if >=0 and not =1 (Z=0) then error  -> C=1
        cmp #$40        ; high byte=1 check low byte - compare with 64 ($40) -> 256 + 64 = 320 - if >=320 -> C=1
valx_d: rts

check_y:                ; validates that y >= 0 & y < 200 - Input: A            -> C=1 => NOT OK
        cmp #200
        rts

get_and_validate_xy:    ; read through basic the parameters x, y and stores the point depending on Y
        tya
        pha
        jsr FRMNUM      ; get an input (x)
        jsr GETADR      ; and convert to 16 bit integer (in LINNUM)
        ldx LINNUM+1    ; check high byte
        lda LINNUM
        jsr check_x
        bcs val_nok
        jsr CHKCOM      ; checks for a ',' -> ?SYNTAX ERROR if not
        jsr FRMNUM      ; get an input (y)
        jsr CONINT      ; convert to interger (in X-Reg) -> error if < 0
        pla
        tay
        txa
        jsr check_y
        bcs val_nok
        sta PY,y
        lda LINNUM
        sta PX,y
        lda LINNUM+1
        sta PX+1,y
        rts
val_nok:
        jmp IQERR       ; error "?ILLEGAL QUANTITY ERROR"

validate_solid:
        cpx #2          ; compare the value in X with 2
        bcc solid_ok    ; if X < 2 (i.e. 0 or 1), valid
        jmp IQERR       ; if X >= 2, throw "?ILLEGAL QUANTITY ERROR"
solid_ok:
        rts

; =============================================================================
; PLOT / UNPLOT LOGIC   unplot is only used internally
; =============================================================================
DO_PLOT:
        ldy #0          ; store x,y in PX/PY
        jsr get_and_validate_xy
        jsr CHRGOT
plot:   lda PX+1        ; PX high byte - x [0..319] can have a 9th bit
        lsr a           ; which is shifted into carry
        lda PX          ; PX low  byte is then shifted right 3 time (taking the 9th bit into the first shift
        ror a
        lsr a
        lsr a           ; -> PX / 8
        ldy PY
        clc
        adc LINE_LOW,y
        sta ADDR
        lda LINE_HIGH,y
        adc #0
        sta ADDR+1      ; 40 * PY -> using the lookup table LINE
        lda PX          ; ADDR is calculated - now the byte
        and #%00000111  ; PX mod 8
        tax
        lda BITS,x      ; bitmask as of lookup table BITS
        ldy #0
        ora (ADDR),y
        sta (ADDR),y    ; set the bit in the ADDR with OR
        rts

unplot: lda PX+1        ; Identical pixel calculation
        lsr a
        lda PX
        ror a
        lsr a
        lsr a
        ldy PY
        clc
        adc LINE_LOW,y
        sta ADDR
        lda LINE_HIGH,y
        adc #0
        sta ADDR+1
        lda PX
        and #%00000111
        tax
        lda BITS,x      ; Get the regular mask
        eor #$FF        ; Invert it: the target bit turns 0, all others 1
        ldy #0
        and (ADDR),y    ; Clear the bit with AND
        sta (ADDR),y
        rts

; =============================================================================
; LINE x0, y0, x1, y0   draws a line from (x0,y0) to (x1,y1)
; =============================================================================
DO_LINE:
        ldy #3          ; store x,y in X0/Y0
        jsr get_and_validate_xy
        jsr CHKCOM      ; checks for a ',' -> ?SYNTAX ERROR if not
        ldy #6          ; store x,y in X1/Y1
        jsr get_and_validate_xy
        jsr CHRGOT
line:   lda X0
        sta PX
        lda X0+1
        sta PX+1
        lda Y0
        sta PY          ; start at (PX|PY)=(X0|Y0) - preparation for the loop starting on start:
; DX: abs(X1 - X0)      ; SX = +1 for right | -1 for left
        lda #1
        sta SX
        lda #0
        sta SX+1        ; SX = $0001 = +1
        sec
        lda X1
        sbc X0
        sta DX
        lda X1+1
        sbc X0+1
        sta DX+1        ; DX = X1 - X0
        bpl line_across ; if DX > 0 line goes right: skip - else continue
        sec
        lda #0
        sbc DX
        sta DX
        lda #0
        sbc DX+1
        sta DX+1        ; DX was < 0 -> abs(DX) = - DX
        lda #$FF
        sta SX
        sta SX+1        ; SX = $FFFF = -1
line_across:
; DY: -abs(Y1 - Y0)     ; SY = +1 for down | -1 for up
        lda #$FF
        sta SY          ; SX = $FF = -1 for up
        sec
        lda Y1
        sbc Y0
        sta DY
        lda #0
        sbc #0
        sta DY+1        ; DY = Y1 - Y0 (with two bytes)
        bmi line_start  ; if DY < 0 line goes up : skip - else continue
        sec
        lda #0
        sbc DY
        sta DY
        lda #0
        sbc DY+1
        sta DY+1        ; DY was > 0 -> -abs(DY) = - DY
        lda #1
        sta SY          ; SX = $01 = +1  for down
line_start:
        clc
        lda DX
        adc DY
        sta ERR
        lda DX+1
        adc DY+1
        sta ERR+1       ; ERR = DX + DY
line_pixel:
        jsr plot
        lda PX
        cmp X1
        bne line_on
        lda PX+1
        cmp X1+1
        bne line_on
        lda PY
        cmp Y1
        bne line_on
        rts             ; ((X!/Y1) reached -> done
line_on:
        lda ERR
        asl a
        sta E2
        lda ERR+1
        rol a
        sta E2+1        ; E2 = 2x ERR
; if E2 >= DY  ->  x moves:  ERR += DY and PX += SX
        sec
        lda E2
        sbc DY
        lda E2+1
        sbc DY+1
        bmi line_no_x
        clc
        lda ERR
        adc DY
        sta ERR
        lda ERR+1
        adc DY+1
        sta ERR+1
        clc
        lda PX
        adc SX
        sta PX
        lda PX+1
        adc SX+1
        sta PX+1
line_no_x:
; if E2 <= DX  ->  y moves:  ERR += DX and PY += SY
        sec
        lda DX
        sbc E2
        lda DX+1
        sbc E2+1
        bmi line_pixel  ; loop around as E2 > DX
        clc
        lda ERR
        adc DX
        sta ERR
        lda ERR+1
        adc DX+1
        sta ERR+1
        clc
        lda PY
        adc SY
        sta PY
        jmp line_pixel  ; loop around

; =============================================================================
; RECT x0, y0, x1, y0, solid   draws an outline rectangle or filled box
;                              using the "plot" implementation
; =============================================================================
DO_RECT:
        ldy #3          ; store x,y in X0/Y0
        jsr get_and_validate_xy
        jsr CHKCOM      ; checks for a ',' -> ?SYNTAX ERROR if not
        ldy #6          ; store x,y in X1/Y1
        jsr get_and_validate_xy
        jsr CHKCOM      ; checks for a ',' for the 5th parameter

        jsr FRMNUM      ; Fetch "solid" parameter
        jsr CONINT
        jsr validate_solid ; checks if it is 0 or 1
        stx T_TMP       ; Store solid value safely
        jsr CHRGOT      ; Refresh flags

; prepare directions (shared by RECT and BOX structure)
        lda #1
        sta DX
        lda #0
        sta DX+1        ; Default right: DX = $0001
        sec
        lda X1
        sbc X0
        lda X1+1
        sbc X0+1
        bpl rect_dy     ; check X1 >= X0 -> DX = +1 skip
        lda #$FF
        sta DX
        sta DX+1        ; X1 < X0 = left -> set DX = $FFFF (-1)
rect_dy:
        lda #1
        sta DY          ; Default down: DY = $01
        lda Y1
        cmp Y0
        bcs rect_check_mode ; check Y1 >= Y0 -> DY = +1 skip
        lda #$FF
        sta DY          ; Y1 < Y0 = up -> set DY = $FF (-1)
rect_check_mode:
        lda T_TMP       ; Check solid parameter
        bne box_start   ; If solid = 1, jump to filled box execution!

; --- Outline RECT logic ---
rect_hs:
        lda X0
        sta PX
        lda X0+1
        sta PX+1        ; PX = X0
rect_hl:
        lda Y0
        sta PY
        jsr plot        ; draw top
        lda Y1
        sta PY
        jsr plot        ; draw bottom
        lda PX
        cmp X1
        bne rect_hn
        lda PX+1
        cmp X1+1
        beq rect_vs     ; if PX == X1 -> horizontal done!
rect_hn:
        clc
        lda PX
        adc DX
        sta PX
        lda PX+1
        adc DX+1
        sta PX+1        ; PX = PX + DX
        jmp rect_hl
rect_vs:
        lda Y0
        sta PY          ; PY = Y0
rect_vl:
        lda X0
        sta PX
        lda X0+1
        sta PX+1
        jsr plot        ; draw left
        lda X1
        sta PX
        lda X1+1
        sta PX+1
        jsr plot        ; draw right
        lda PY
        cmp Y1
        beq rect_done   ; if PY == Y1 -> vertical done!
        clc
        lda PY
        adc DY
        sta PY          ; PY = PY + DY
        jmp rect_vl
rect_done:
        rts

; --- Solid BOX logic (integrated) ---
box_start:
        lda Y0
        sta PY          ; PY = Y0
box_yloop:
        lda X0
        sta PX
        lda X0+1
        sta PX+1        ; PX = X0
box_xloop:
        jsr plot        ; draw pixel at (PX|PY)
        lda PX
        cmp X1
        bne box_xn
        lda PX+1
        cmp X1+1
        beq box_xd      ; if PX == X1 -> line done!
box_xn:
        clc
        lda PX
        adc DX
        sta PX
        lda PX+1
        adc DX+1
        sta PX+1        ; PX = PX + DX
        jmp box_xloop
box_xd:
        lda PY
        cmp Y1
        beq rect_done   ; if PY == Y1 -> box done!
        clc
        lda PY
        adc DY
        sta PY          ; PY = PY + DY
        jmp box_yloop

; =============================================================================
; ERASE x0, y0, x1, y0   Clears a rectangular area using unplot loop
; =============================================================================
DO_ERASE:
        ldy #3          ; store x,y in X0/Y0
        jsr get_and_validate_xy
        jsr CHKCOM      ; checks for a ',' -> ?SYNTAX ERROR if not
        ldy #6          ; store x,y in X1/Y1
        jsr get_and_validate_xy
        jsr CHRGOT
; directions setup for erasing
        lda #1
        sta DX
        lda #0
        sta DX+1        ; Default right: DX = $0001
        sec
        lda X1
        sbc X0
        lda X1+1
        sbc X0+1
        bpl erase_dy    ; check X1 >= X0
        lda #$FF
        sta DX
        sta DX+1        ; left direction
erase_dy:
        lda #1
        sta DY          ; Default down
        lda Y1
        cmp Y0
        bcs erase_start
        lda #$FF
        sta DY          ; up direction
erase_start:
        lda Y0
        sta PY          ; PY = Y0
erase_yloop:
        lda X0
        sta PX
        lda X0+1
        sta PX+1        ; PX = X0
erase_xloop:
        jsr unplot      ; wipe pixel at (PX|PY) using inverted mask!
        lda PX
        cmp X1
        bne erase_xn
        lda PX+1
        cmp X1+1
        beq erase_xd    ; line done
erase_xn:
        clc
        lda PX
        adc DX
        sta PX
        lda PX+1
        adc DX+1
        sta PX+1
        jmp erase_xloop
erase_xd:
        lda PY
        cmp Y1
        beq erase_done  ; full area erased
        clc
        lda PY
        adc DY
        sta PY
        jmp erase_yloop
erase_done:
        rts

; =============================================================================
; OVAL x, y, rx, ry, solid   draws an ellipse or filled disc at midpoint (x,y)
;                            uses Midpoint Ellipse Algorithm
; =============================================================================
DO_ELLIPSE:
        ldy #0          ; Fetch and validate center X/Y
        jsr get_and_validate_xy
        jsr CHKCOM      ; Check comma

        jsr FRMNUM      ; Fetch RX
        jsr CONINT
        stx RX          ; Store
        jsr CHKCOM      ; Check comma

        jsr FRMNUM      ; Fetch RY
        jsr CONINT
        stx RY          ; Store
        jsr CHKCOM      ; Check comma for the 5th parameter

        jsr FRMNUM      ; Fetch "solid" parameter
        jsr CONINT
        jsr validate_solid ; checks if it is 0 oder 1
        stx FILLING
        jsr CHRGOT      ; Refresh BASIC flags

        ; Save center coordinates
        lda PX
        sta CX_M
        lda PX+1
        sta CX_M+1
        lda PY
        sta CY_M
        
        ; 1. PRECALCULATE 24-BIT CONSTANTS (STRICT 3-BYTE INITIALIZATION)
        ; Calculate RX2 (3 Bytes)
        lda RX
        jsr ell_calc_square
        sta RX2
        stx RX2+1
        lda #0
        sta RX2+2

        ; Calculate TWO_RX2 = 2 * RX2 (3 Bytes)
        clc
        lda RX2
        asl a
        sta TWO_RX2
        lda RX2+1
        rol a
        sta TWO_RX2+1
        lda RX2+2
        rol a
        sta TWO_RX2+2

        ; Calculate RY2 (3 Bytes)
        lda RY
        jsr ell_calc_square
        sta RY2
        stx RY2+1
        lda #0
        sta RY2+2

        ; Calculate TWO_RY2 = 2 * RY2 (3 Bytes)
        clc
        lda RY2
        asl a
        sta TWO_RY2
        lda RY2+1
        rol a
        sta TWO_RY2+1
        lda RY2+2
        rol a
        sta TWO_RY2+2

        ; 2. INITIALIZE LOOP VARIABLES (X = 0, Y = RY)
        lda #0
        sta X_V
        sta X_V+1

        lda RY
        sta Y_V
        lda #0
        sta Y_V+1

        ; 3. INITIALIZE 24-BIT DYNAMIC TERMS
        ; px = 0
        lda #0
        sta PX_V
        sta PX_V+1
        sta PX_V+2

        ; py = TWO_RX2 * Y_V (Linear 24-bit addition loop)
        sta PY_V
        sta PY_V+1
        sta PY_V+2
        ldy RY
        beq ell_init_p
ell_py_loop:
        clc
        lda PY_V
        adc TWO_RX2
        sta PY_V
        lda PY_V+1
        adc TWO_RX2+1
        sta PY_V+1
        lda PY_V+2
        adc TWO_RX2+2
        sta PY_V+2
        dey
        bne ell_py_loop

ell_init_p:
        ; Initial p = RY2 - (RX2 * RY) + 0.25 * RX2
        ; Step A: T_TMP = RX2 * RY
        lda #0
        sta T_TMP
        sta T_TMP+1
        sta T_TMP+2
        ldy RY
        beq ell_p_sub
ell_p_mult:
        clc
        lda T_TMP
        adc RX2
        sta T_TMP
        lda T_TMP+1
        adc RX2+1
        sta T_TMP+1
        lda T_TMP+2
        adc RX2+2
        sta T_TMP+2
        dey
        bne ell_p_mult

ell_p_sub:
        ; Step B: P_ERR = RY2 - T_TMP
        sec
        lda RY2
        sbc T_TMP
        sta P_ERR
        lda RY2+1
        sbc T_TMP+1
        sta P_ERR+1
        lda RY2+2
        sbc T_TMP+2
        sta P_ERR+2

        ; Step C: Add the missing textbook term (0.25 * RX2) to fix RY < 16 collapse!
        ; We approximate 0.25 * RX2 safely by dividing TWO_RX2 by 8 (shifts)
        lda TWO_RX2
        sta T_TMP
        lda TWO_RX2+1
        sta T_TMP+1
        lda TWO_RX2+2
        sta T_TMP+2

        ldy #3          ; Shift right 3 times (= divide by 8)
ell_p_div8:
        lsr T_TMP+2
        ror T_TMP+1
        ror T_TMP
        dey
        bne ell_p_div8

        clc             ; Final initial p1 setup
        lda P_ERR
        adc T_TMP
        sta P_ERR
        lda P_ERR+1
        adc T_TMP+1
        sta P_ERR+1
        lda P_ERR+2
        adc T_TMP+2
        sta P_ERR+2

; MAIN LOOP: PHASE 1 (Flat region, slope < 1)
; -------------------------------------------
ell_phase1_loop:
        jsr ell_plot_4_points

        ; Check loop condition: while (px < py)
        sec
        lda PX_V
        sbc PY_V
        lda PX_V+1
        sbc PY_V+1
        lda PX_V+2
        sbc PY_V+2
        bcc ell_p1_continue
        jmp ell_phase1_done

ell_p1_continue:
        ; X_V++
        inc X_V
        bne ell_p1_x_ok
        inc X_V+1
ell_p1_x_ok:

        ; px += TWO_RY2
        clc
        lda PX_V
        adc TWO_RY2
        sta PX_V
        lda PX_V+1
        adc TWO_RY2+1
        sta PX_V+1
        lda PX_V+2
        adc TWO_RY2+2
        sta PX_V+2
        lda P_ERR+2
        bpl ell_p1_positive
        jmp ell_p1_neg

ell_p1_positive:
        ; ELSE-BRANCH: p >= 0
        ; Y_V--
        sec
        lda Y_V
        sbc #1
        sta Y_V
        lda Y_V+1
        sbc #0
        sta Y_V+1

        ; py -= TWO_RX2
        sec
        lda PY_V
        sbc TWO_RX2
        sta PY_V
        lda PY_V+1
        sbc TWO_RX2+1
        sta PY_V+1
        lda PY_V+2
        sbc TWO_RX2+2
        sta PY_V+2

        ; p += RY2 + px - py
        clc
        lda P_ERR
        adc RY2
        sta P_ERR
        lda P_ERR+1
        adc RY2+1
        sta P_ERR+1
        lda P_ERR+2
        adc RY2+2
        sta P_ERR+2

        clc
        lda P_ERR
        adc PX_V
        sta P_ERR
        lda P_ERR+1
        adc PX_V+1
        sta P_ERR+1
        lda P_ERR+2
        adc PX_V+2
        sta P_ERR+2

        sec
        lda P_ERR
        sbc PY_V
        sta P_ERR
        lda P_ERR+1
        sbc PY_V+1
        sta P_ERR+1
        lda P_ERR+2
        sbc PY_V+2
        sta P_ERR+2
        jmp ell_phase1_loop

ell_p1_neg:
        ; IF-BRANCH: p < 0
        ; p += RY2 + px
        clc
        lda P_ERR
        adc RY2
        sta P_ERR
        lda P_ERR+1
        adc RY2+1
        sta P_ERR+1
        lda P_ERR+2
        adc RY2+2
        sta P_ERR+2

        clc
        lda P_ERR
        adc PX_V
        sta P_ERR
        lda P_ERR+1
        adc PX_V+1
        sta P_ERR+1
        lda P_ERR+2
        adc PX_V+2
        sta P_ERR+2
        jmp ell_phase1_loop


; INITIALIZATION FOR PHASE 2 (Unbending Strict 24-Bit Transition)
; ---------------------------------------------------------------
ell_phase1_done:
        ; Formula: p2 = p1 + ry² + rx² * (1 - 2*y) + px - py (Strict 24-bit logic)
        ; 1. T_TMP = RY2 - PX_V
        sec
        lda RY2
        sbc PX_V
        sta T_TMP
        lda RY2+1
        sbc PX_V+1
        sta T_TMP+1
        lda RY2+2
        sbc PX_V+2
        sta T_TMP+2

        ; 2. T_TMP = T_TMP + RX2
        clc
        lda T_TMP
        adc RX2
        sta T_TMP
        lda T_TMP+1
        adc RX2+1
        sta T_TMP+1
        lda T_TMP+2
        adc RX2+2
        sta T_TMP+2

        ; 3. T_TMP = T_TMP - PY_V
        sec
        lda T_TMP
        sbc PY_V
        sta T_TMP
        lda T_TMP+1
        sbc PY_V+1
        sta T_TMP+1
        lda T_TMP+2
        sbc PY_V+2
        sta T_TMP+2

        ; 4. Divide T_TMP by 2 (Arithmetic shift right)
        lda T_TMP+2
        cmp #$80
        ror T_TMP+2
        ror T_TMP+1
        ror T_TMP

        ; 5. p2 = p1 + T_TMP
        clc
        lda P_ERR
        adc T_TMP
        sta P_ERR
        lda P_ERR+1
        adc T_TMP+1
        sta P_ERR+1
        lda P_ERR+2
        adc T_TMP+2
        sta P_ERR+2

; MAIN LOOP: PHASE 2 (Steep region, slope > 1)
; --------------------------------------------
ell_phase2_loop:
        jsr ell_plot_4_points

        ; Loop condition: while (Y_V > 0)
        lda Y_V
        ora Y_V+1
        bne ell_p2_continue
        jmp ell_ellipse_done

ell_p2_continue:
        ; Y_V--
        sec
        lda Y_V
        sbc #1
        sta Y_V
        lda Y_V+1
        sbc #0
        sta Y_V+1

        ; py -= TWO_RX2
        sec
        lda PY_V
        sbc TWO_RX2
        sta PY_V
        lda PY_V+1
        sbc TWO_RX2+1
        sta PY_V+1
        lda PY_V+2
        sbc TWO_RX2+2
        sta PY_V+2

        ; if (p > 0)
        lda P_ERR+2
        bmi ell_p2_neg

        ; ELSE-BRANCH: p > 0
        ; p += RX2 - py
        sec
        lda RX2
        sbc PY_V
        sta T_TMP
        lda RX2+1
        sbc PY_V+1
        sta T_TMP+1
        lda RX2+2
        sbc PY_V+2
        sta T_TMP+2

        clc
        lda P_ERR
        adc T_TMP
        sta P_ERR
        lda P_ERR+1
        adc T_TMP+1
        sta P_ERR+1
        lda P_ERR+2
        adc T_TMP+2
        sta P_ERR+2
        jmp ell_phase2_loop

ell_p2_neg:
        ; IF-BRANCH: p <= 0
        ; X_V++
        inc X_V
        bne ell_p2_x_ok
        inc X_V+1
ell_p2_x_ok:

        ; px += TWO_RY2
        clc
        lda PX_V
        adc TWO_RY2
        sta PX_V
        lda PX_V+1
        adc TWO_RY2+1
        sta PX_V+1
        lda PX_V+2
        adc TWO_RY2+2
        sta PX_V+2

        ; p += RX2 - py + px
        sec
        lda RX2
        sbc PY_V
        sta T_TMP
        lda RX2+1
        sbc PY_V+1
        sta T_TMP+1
        lda RX2+2
        sbc PY_V+2
        sta T_TMP+2

        clc
        lda P_ERR
        adc T_TMP
        sta P_ERR
        lda P_ERR+1
        adc T_TMP+1
        sta P_ERR+1
        lda P_ERR+2
        adc T_TMP+2
        sta P_ERR+2

        clc
        lda P_ERR
        adc PX_V
        sta P_ERR
        lda P_ERR+1
        adc PX_V+1
        sta P_ERR+1
        lda P_ERR+2
        adc PX_V+2
        sta P_ERR+2
        jmp ell_phase2_loop

ell_ellipse_done:
        rts

; =============================================================================
; PART 4: SAFE PLOTTING SUBROUTINES WITH ISOLATED BYTE $02B6
; =============================================================================
ell_plot_4_points:
        lda FILLING
        bne ell_fill_columns_secure
        jmp ell_draw_outline_only

ell_fill_columns_secure:
        ; Pre-check: If Y_V is already 0, just draw 2 single outline points
        lda Y_V
        ora Y_V+1
        bne ell_fill_continue
        jmp ell_draw_outline_only

ell_fill_continue:
        ; --- RIGHT COLUMN: CX_M + X_V ---
        clc
        lda CX_M
        adc X_V
        sta PX
        lda CX_M+1
        adc X_V+1
        sta PX+1

        sec
        lda CY_M
        sbc Y_V
        sta PY          ; PY = Start Y (Bottom)
        clc
        lda CY_M
        adc Y_V
        sta Y_TMP

        ; Pre-calculate the exact number of steps: (End Y - Start Y)
        sec
        lda Y_TMP
        sbc PY
        tax             ; X register holds the loop counter (pixel count - 1)
        jsr ell_draw_vertical_bar

        ; --- LEFT COLUMN: CX_M - X_V ---
        sec
        lda CX_M
        sbc X_V
        sta PX
        lda CX_M+1
        sbc X_V+1
        sta PX+1
        bcc ell_fill_skip_left

        sec
        lda CY_M
        sbc Y_V
        sta PY          ; PY = Start Y (Bottom)
        clc
        lda CY_M
        adc Y_V
        sta Y_TMP

        sec
        lda Y_TMP
        sbc PY
        tax             ; X register holds the loop counter again
        jsr ell_draw_vertical_bar
ell_fill_skip_left:
        rts

; --- SAFE HELPER: Draws exactly X steps upwards starting from PY ---
ell_draw_vertical_bar:
ell_fill_y_loop:
        txa             ; Save the step counter in accumulator/stack
        pha
        jsr ell_clip_and_plot
        pla             ; Restore step counter
        tax
        cpx #0          ; Checked if all steps are completed
        beq ell_bar_done
        dex             ; Decrement step counter
        inc PY          ; Move up 1 pixel
        jmp ell_fill_y_loop
ell_bar_done:
        rts

ell_draw_outline_only:
        ; Quadrant 1: (CX_M + X_V, CY_M + Y_V) - Bottom Right
        clc
        lda CX_M
        adc X_V
        sta PX
        lda CX_M+1
        adc X_V+1
        sta PX+1
        clc
        lda CY_M
        adc Y_V
        sta PY
        jsr ell_clip_and_plot

        ; Quadrant 2: (CX_M - X_V, CY_M + Y_V) - Bottom Left
        sec
        lda CX_M
        sbc X_V
        sta PX
        lda CX_M+1
        sbc X_V+1
        sta PX+1
        bcc ell_skip_p2
        clc
        lda CY_M
        adc Y_V
        sta PY
        jsr ell_clip_and_plot
ell_skip_p2:
        ; Quadrant 3: (CX_M + X_V, CY_M - Y_V) - Top Right
        clc
        lda CX_M
        adc X_V
        sta PX
        lda CX_M+1
        adc X_V+1       ; FIXED: Changed sbc to adc to prevent carry corruption!
        sta PX+1
        sec
        lda CY_M
        sbc Y_V
        sta PY
        bcc ell_skip_p3
        jsr ell_clip_and_plot
ell_skip_p3:
        ; Quadrant 4: (CX_M - X_V, CY_M - Y_V) - Top Left
        sec
        lda CX_M
        sbc X_V
        sta PX
        lda CX_M+1
        sbc X_V+1
        sta PX+1
        bcc ell_clip_out
        sec
        lda CY_M
        sbc Y_V
        sta PY
        bcc ell_clip_out
        jsr ell_clip_and_plot
ell_clip_out:
        rts

ell_clip_and_plot:
        ldx PX+1
        lda PX
        jsr check_x
        bcs ell_plot_out
        lda PY
        jsr check_y
        bcs ell_plot_out
        jsr plot
ell_plot_out:
        rts

; =============================================================================
; PERFECT 8-BIT X 8-BIT -> 16-BIT SQUARING ROUTINE
; =============================================================================
ell_calc_square:
        sta ADDR
        sta SQ_CPY
        lda #0
        sta ADDR+1
        tax
        tay
ell_sq_loop:
        lsr SQ_CPY
        bcc ell_sq_skip

        tya
        clc
        adc ADDR
        tay
        txa
        adc ADDR+1
        tax
ell_sq_skip:
        asl ADDR
        rol ADDR+1
        lda SQ_CPY
        bne ell_sq_loop
        tya
        rts

; Lookup Table:
LINE_LOW:
        .repeat 200, n
        .byte <(BITMAP + 40 * n)
        .endrepeat
LINE_HIGH:
        .repeat 200, n
        .byte >(BITMAP + 40 * n)
        .endrepeat

; The bit of each pixel in its byte: the pixel on the left is bit 7.
BITS:   .byte %10000000, %01000000, %00100000, %00010000
        .byte %00001000, %00000100, %00000010, %00000001
