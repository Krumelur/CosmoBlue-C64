; =====================================================================================
; Dialog (#11, #87): a full-screen question with two answers. A program in the mini-game
; frame (#28). The engine starts it for a death (Retry / Give up) and for RUN/STOP (Quit
; to main menu? Yes / No); it knows nothing about either: `dialog` in src/engine/main.s
; copies the text to DLG_TEXT and gets the number of the answer back.
;
; Text at DLG_TEXT (screen codes): title, DLG_SEP, message (may be empty), DLG_SEP, first
; answer, DLG_SEP, second answer, 0. At most 512 bytes; tools/cbscript.py (dialog_text)
; builds it and checks that the message fits into MAXLINES lines.
; Result: A = 0 first answer, 1 second answer.
;
; Look: as the main menu (hires bitmap, C64 font, grey buttons whose label turns white
; under the cursor), on black. The cursor starts between the buttons, so a fire button
; pressed too long chooses nothing. No IRQ, no music. The program stays below DLG_TEXT and
; uses no MG_HI: the engine keeps the state saved on entering the room there (SNAP).
; =====================================================================================
.include "mgapi.inc"

SCRBM   = $C000             ; colours of the bitmap; sprite pointers at $C3F8
CHARS   = $C800             ; the engine's copy of the C64 font
BITMAP  = $E000

COL_TITLE = $10             ; white on black
COL_TEXT  = $f0             ; light grey on black
COL_BTN   = $fb             ; the menu's colours (tools/menu_gfx.py): light grey on grey,
COL_HOVER = $1b             ;    white on grey under the cursor
WIDTH    = 36               ; message: columns 2-37, as WIDTH and LINES in cbscript.py
LEFT     = 2
MAXLINES = 14
BTN_W    = 16               ; buttons: 16 x 3 cells
BTN_X0   = 3
BTN_X1   = 21

tp      = MG_ZP_FREE        ; text pointer
gl      = MG_ZP_FREE+2      ; glyph
bp      = MG_ZP_FREE+4      ; bitmap
sp_     = MG_ZP_FREE+6      ; colour cell
col     = MG_ZP_FREE+8
row     = MG_ZP_FREE+9
colour  = MG_ZP_FREE+10
len     = MG_ZP_FREE+11
nlines  = MG_ZP_FREE+12
brow    = MG_ZP_FREE+13     ; first row of the buttons
hov     = MG_ZP_FREE+14     ; button under the cursor, $ff none
i       = MG_ZP_FREE+15
last    = MG_ZP_FREE+16     ; last space in the line
cnt     = MG_ZP_FREE+17

.segment "HEADER"
        .word mg_end - MG_BASE

.segment "CODE"
        .assert * = MG_ENTRY, lderror, "entry"
        sei
        lda #0
        sta $d01a
        sta $d015
        sta $d010
        sta $d020
        sta $d021
        lda #$0b                ; screen off while it is drawn
        sta $d011
        jsr clear
        jsr split
        jsr wrap
        ; centred vertically: title, blank, message, 2 blanks, buttons (3 rows)
        lda nlines
        beq :+
        clc
        adc #1                  ; the blank line above the message
:       clc
        adc #1+2+3
        sta cnt
        lda #25
        sec
        sbc cnt
        lsr
        sta row
        lda #COL_TITLE
        sta colour
        ldx #0
        lda #0
        ldy #40
        jsr centred
        inc row
        lda nlines
        beq @btn
        inc row
        lda #COL_TEXT
        sta colour
        lda #0
        sta i
@ln:    ldx i
        lda line_lo,x
        sta tp
        lda line_hi,x
        sta tp+1
        lda line_len,x
        sta len
        lda #LEFT
        sta col
        jsr print
        inc row
        inc i
        lda i
        cmp nlines
        bne @ln
@btn:   inc row
        inc row
        lda row
        sta brow
        inc row                 ; the labels: middle row of the buttons
        lda #COL_BTN
        sta colour
        lda #BTN_X0
        ldx #2
        ldy #BTN_W
        jsr centred
        lda #BTN_X1
        ldx #3
        ldy #BTN_W
        jsr centred
        lda #COL_BTN
        ldx #0
        jsr btn_col
        lda #COL_BTN
        ldx #1
        jsr btn_col
        lda #$ff
        sta hov

        lda #160                ; cursor between the buttons
        sta MG_ZP_CX
        lda #0
        sta MG_ZP_CX+1
        lda brow
        asl
        asl
        asl
        adc #12
        sta MG_ZP_CY
        lda #$08                ; hires bitmap at $E000, colours at $C000
        sta $d018
        sta $d016
        jsr MG_WAITFRAME
        jsr MG_CURSOR_ON
        lda #$3b
        sta $d011

loop:   jsr MG_WAITFRAME
        jsr MG_READJOY
        php
        jsr MG_CURSOR
        jsr hover
        plp
        bcc loop
        lda hov
        bmi loop
        pha
        lda #0
        sta $d015
        pla
        rts

; Bitmap and colour cells cleared
clear:  lda #<BITMAP
        sta bp
        lda #>BITMAP
        sta bp+1
        ldx #31                 ; $E000-$FEFF, then up to $FF3F: not the vectors
        ldy #0
        tya
@b:     sta (bp),y
        iny
        bne @b
        inc bp+1
        dex
        bne @b
@b2:    sta BITMAP+$1f00,y
        iny
        cpy #$40
        bne @b2
        ldx #0
@c:     sta SCRBM,x
        sta SCRBM+$100,x
        sta SCRBM+$200,x
        sta SCRBM+$2e8,x        ; up to $C3E7
        inx
        bne @c
        rts

; DLG_TEXT -> fld_lo/fld_hi: start of the 4 fields; every separator becomes a 0
split:  lda #<DLG_TEXT
        sta tp
        sta fld_lo
        lda #>DLG_TEXT
        sta tp+1
        sta fld_hi
        ldx #1
        ldy #0
@l:     lda (tp),y
        beq @r
        cmp #DLG_SEP
        bne @n
        tya
        sta (tp),y
        lda tp                  ; the next field starts behind it
        clc
        adc #1
        sta fld_lo,x
        lda tp+1
        adc #0
        sta fld_hi,x
        inx
@n:     inc tp
        bne @l
        inc tp+1
        bne @l
@r:     rts

; The message (field 1) -> line_lo/hi/len, broken at spaces; nlines
wrap:   lda fld_lo+1
        sta tp
        lda fld_hi+1
        sta tp+1
        lda #0
        sta nlines
@line:  ldy #0
@sk:    lda (tp),y              ; no spaces at the start of a line
        beq @r
        cmp #32
        bne @go
        inc tp
        bne @sk
        inc tp+1
        bne @sk
@go:    lda #WIDTH              ; a word longer than the line is cut
        sta last
@c:     lda (tp),y
        beq @end                ; the rest fits
        cmp #32
        bne :+
        sty last
:       iny
        cpy #WIDTH+1            ; a space right behind the line is a break too
        bne @c
        ldy last
@end:   sty len
        ldx nlines
        cpx #MAXLINES
        bcs @r
        lda tp
        sta line_lo,x
        lda tp+1
        sta line_hi,x
        tya
        sta line_len,x
        inc nlines
        clc
        adc tp
        sta tp
        bcc @line
        inc tp+1
        bne @line
@r:     rts

; X = field, A = left column, Y = width: the field centred there, in row `row`
centred:
        sta col
        sty cnt
        lda fld_lo,x
        sta tp
        lda fld_hi,x
        sta tp+1
        ldy #0
@l:     lda (tp),y
        beq @e
        iny
        bne @l
@e:     sty len
        lda cnt
        sec
        sbc len
        lsr
        clc
        adc col
        sta col
        ; fall through

; tp, len = text -> bitmap and colour cells at col, row
print:  ldx row
        lda col
        clc
        adc scr_lo,x
        sta sp_
        lda scr_hi,x
        adc #0
        sta sp_+1
        lda #0                  ; bitmap = row start + col * 8
        sta bp+1
        lda col
        asl
        asl
        asl
        rol bp+1                ; col < 40: only the last shift can carry
        clc
        adc row_lo,x
        sta bp
        lda bp+1
        adc row_hi,x
        sta bp+1
        lda #0
        sta cnt
@ch:    ldy cnt
        cpy len
        beq @r
        lda colour
        sta (sp_),y
        lda #0
        sta gl+1
        lda (tp),y              ; glyph = CHARS + code * 8
        asl
        rol gl+1
        asl
        rol gl+1
        asl
        rol gl+1
        sta gl
        lda gl+1
        adc #>CHARS             ; C = 0: codes are below 128
        sta gl+1
        ldy #7
@g:     lda (gl),y
        sta (bp),y
        dey
        bpl @g
        lda bp
        clc
        adc #8
        sta bp
        bcc :+
        inc bp+1
:       inc cnt
        bne @ch
@r:     rts

; The button under the cursor gets the hover colour, the one before the normal one
hover:  ldx #$ff
        lda MG_ZP_CY
        lsr
        lsr
        lsr
        sec
        sbc brow
        cmp #3                  ; (a row above wraps to a big number)
        bcs @set
        lda MG_ZP_CX+1
        lsr
        lda MG_ZP_CX
        ror
        lsr
        lsr                     ; column
        sec
        sbc #BTN_X0
        cmp #BTN_W
        bcs :+
        ldx #0
        beq @set
:       sbc #BTN_X1-BTN_X0      ; C = 1
        cmp #BTN_W
        bcs @set
        ldx #1
@set:   cpx hov
        beq @r
        txa
        pha
        ldx hov
        bmi :+
        lda #COL_BTN
        jsr btn_col
:       pla
        sta hov
        tax
        bmi @r
        lda #COL_HOVER
        jmp btn_col
@r:     rts

; X = button, A = colour of its cells
btn_col:
        sta colour
        lda btn_x,x
        sta col
        ldx brow
        lda #3
        sta cnt
@row:   lda scr_lo,x
        clc
        adc col
        sta sp_
        lda scr_hi,x
        adc #0
        sta sp_+1
        ldy #BTN_W-1
        lda colour
@c:     sta (sp_),y
        dey
        bpl @c
        inx
        dec cnt
        bne @row
        rts

.segment "RODATA"
btn_x:  .byte BTN_X0, BTN_X1
row_lo: .repeat 25, r
        .byte <(BITMAP + r*320)
        .endrepeat
row_hi: .repeat 25, r
        .byte >(BITMAP + r*320)
        .endrepeat
scr_lo: .repeat 25, r
        .byte <(SCRBM + r*40)
        .endrepeat
scr_hi: .repeat 25, r
        .byte >(SCRBM + r*40)
        .endrepeat
mg_end:

.segment "BSS"
fld_lo: .res 4
fld_hi: .res 4
line_lo: .res MAXLINES
line_hi: .res MAXLINES
line_len: .res MAXLINES
bss_end:
        .assert bss_end <= DLG_TEXT, lderror, "the dialog program overwrites its text"
